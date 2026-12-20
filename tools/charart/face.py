"""Stylised heads (face shapes) with projected decal features: Eyes, Brows, Mouth (+ blend shapes).

Run: python tools/charart/face.py [shape ...]   -> assets/custom/characters/face/<shape>.glb
Also exports head_sdf() for hair/hat builders (they fit shells around it).
"""
import sys
import os
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cc
import sdf as S

HEAD_C = np.array([0.0, -0.005, 1.50], np.float32)
HEAD_DZ = -0.035   # the whole head sits this much lower than the design coordinates below (shorter neck)

SHAPES = {
    # base radii, cheek (offset, r), jaw (centre z, radii), chin, extra jaw corners
    "round": dict(base=(0.268, 0.25, 0.25), cheek=((0.118, -0.115, 1.395), 0.118), jaw=((0, -0.085, 1.355), (0.15, 0.13, 0.10)),
                  chin=None, corners=None, eye_dx=0.098, eye_z=1.458, eye_s=1.0),
    "oval": dict(base=(0.245, 0.245, 0.262), cheek=((0.105, -0.12, 1.40), 0.10), jaw=((0, -0.09, 1.335), (0.125, 0.12, 0.11)),
                 chin=((0, -0.135, 1.30), (0.05, 0.05, 0.045)), corners=None, eye_dx=0.092, eye_z=1.462, eye_s=0.95),
    "heart": dict(base=(0.265, 0.248, 0.255), cheek=((0.125, -0.12, 1.42), 0.105), jaw=((0, -0.09, 1.34), (0.10, 0.11, 0.10)),
                  chin=((0, -0.13, 1.295), (0.04, 0.045, 0.04)), corners=None, eye_dx=0.10, eye_z=1.462, eye_s=1.05),
    "square": dict(base=(0.262, 0.25, 0.25), cheek=((0.12, -0.11, 1.40), 0.105), jaw=((0, -0.085, 1.345), (0.15, 0.13, 0.105)),
                   chin=((0, -0.13, 1.31), (0.07, 0.05, 0.045)), corners=((0.13, -0.06, 1.335), 0.085),
                   eye_dx=0.096, eye_z=1.458, eye_s=0.92),
}


def head_sdf(P, shape="round", ears=True):
    s = SHAPES[shape]
    Q = S.mirror_x(P)
    d = S.ellipsoid(P, HEAD_C, s["base"])
    # slightly flatter back of the skull + fuller cranium
    d = S.smin(d, S.ellipsoid(P, (0, 0.02, 1.56), (s["base"][0] * 0.95, 0.23, 0.2)), 0.05)
    d = S.smin(d, S.sphere(Q, s["cheek"][0], s["cheek"][1]), 0.07)
    d = S.smin(d, S.ellipsoid(P, s["jaw"][0], s["jaw"][1]), 0.06)
    if s["chin"]:
        d = S.smin(d, S.ellipsoid(P, s["chin"][0], s["chin"][1]), 0.04)
    if s["corners"]:
        d = S.smin(d, S.sphere(Q, s["corners"][0], s["corners"][1]), 0.05)
    # button nose
    d = S.smin(d, S.ellipsoid(P, (0, -0.245, 1.418), (0.025, 0.024, 0.02)), 0.022)
    if ears:
        ear = S.ellipsoid(Q, (s["base"][0] - 0.01, 0.015, 1.46), (0.03, 0.045, 0.062), S.rot_z(-12))
        ear = S.sub(ear, S.ellipsoid(Q, (s["base"][0] + 0.012, 0.005, 1.46), (0.014, 0.03, 0.045)), 0.01)
        d = S.smin(d, ear, 0.02)
    return d


def head_sdf_world(P, shape="round", ears=True):
    """head_sdf in final (exported) coordinates."""
    return head_sdf(P - np.array([0, 0, HEAD_DZ], np.float32), shape, ears)


def project(shape, xz, offset, front=True):
    """Project face-plane points (x,z) onto the head surface along +Y (from the front); return 3D + normals."""
    fn = lambda P: head_sdf(P, shape, ears=False)
    n = len(xz)
    lo = np.full(n, -0.5, np.float32)
    hi = np.full(n, 0.05, np.float32)
    for _ in range(40):
        mid = (lo + hi) * 0.5
        P = np.stack([xz[:, 0], mid, xz[:, 1]], axis=1)
        inside = fn(P) < 0
        hi = np.where(inside, mid, hi)
        lo = np.where(inside, lo, mid)
    P = np.stack([xz[:, 0], hi, xz[:, 1]], axis=1).astype(np.float32)
    e = 0.002
    g = np.stack([fn(P + np.array([e, 0, 0], np.float32)) - fn(P - np.array([e, 0, 0], np.float32)),
                  fn(P + np.array([0, e, 0], np.float32)) - fn(P - np.array([0, e, 0], np.float32)),
                  fn(P + np.array([0, 0, e], np.float32)) - fn(P - np.array([0, 0, e], np.float32))], axis=1)
    g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-9
    off = np.asarray(offset, np.float32).reshape(-1, 1) if np.ndim(offset) else offset
    return P + g * off, g


# ---------------------------------------------------------------- 2D feature shapes
def ellipse_patch(cx, cz, rx, rz, rings=5, segs=28, rot=0.0):
    verts = [(cx, cz)]
    faces = []
    ca, sa = np.cos(rot), np.sin(rot)
    for r in range(1, rings + 1):
        f = r / rings
        for s in range(segs):
            t = 2 * np.pi * s / segs
            x, z = rx * f * np.cos(t), rz * f * np.sin(t)
            verts.append((cx + x * ca - z * sa, cz + x * sa + z * ca))
    for s in range(segs):
        faces.append((0, 1 + s, 1 + (s + 1) % segs))
    for r in range(1, rings):
        b0 = 1 + (r - 1) * segs
        b1 = 1 + r * segs
        for s in range(segs):
            s1 = (s + 1) % segs
            faces.append((b0 + s, b1 + s, b1 + s1, b0 + s1))
    return np.array(verts, np.float32), faces


def strip(pts, widths, rows=3):
    """Ribbon along a 2D polyline; widths per point (tapering)."""
    pts = np.asarray(pts, np.float32)
    m = len(pts)
    tang = np.gradient(pts, axis=0)
    tang /= np.linalg.norm(tang, axis=1, keepdims=True) + 1e-9
    nrm = np.stack([-tang[:, 1], tang[:, 0]], axis=1)
    verts = []
    for i in range(m):
        for r in range(rows):
            f = r / (rows - 1) - 0.5
            verts.append(pts[i] + nrm[i] * widths[i] * f)
    faces = []
    for i in range(m - 1):
        for r in range(rows - 1):
            a = i * rows + r
            faces.append((a, a + 1, a + rows + 1, a + rows))
    return np.array(verts, np.float32), faces


def bez(p0, p1, p2, n=16):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2 = (np.asarray(p, np.float32) for p in (p0, p1, p2))
    return (1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t * t * p2


class FeatureMesh:
    def __init__(self, shape):
        self.shape = shape
        self.co = []
        self.faces = []
        self.mats = []
        self.vcol = []
        self.tags = []
        self.n = 0
        self.matnames = []

    def add(self, xz, faces, offset, mat, color=(1, 1, 1), tag="", shade=None):
        p, _ = project(self.shape, xz, offset)
        if mat not in self.matnames:
            self.matnames.append(mat)
        mi = self.matnames.index(mat)
        base = self.n
        self.co.append(p)
        self.faces += [tuple(base + i for i in f) for f in faces]
        self.mats += [mi] * len(faces)
        col = np.tile(np.asarray(color, np.float32), (len(p), 1))
        if shade is not None:
            col *= shade(xz)[:, None]
        self.vcol.append(col)
        self.tags += [tag] * len(p)
        self.n += len(p)

    def build(self, name):
        co = np.concatenate(self.co)
        me = bpy.data.meshes.new(name)
        me.from_pydata(co.tolist(), [], self.faces)
        me.update()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        for mname in self.matnames:
            me.materials.append(cc.material(mname))
        me.polygons.foreach_set("material_index", np.array(self.mats, np.int32))
        cc.shade_smooth(ob)
        col = np.concatenate(self.vcol)
        attr = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        attr.data.foreach_set("color", np.concatenate([col, np.ones((len(col), 1), np.float32)], 1).reshape(-1))
        me.color_attributes.active_color = attr
        self.ob = ob
        self.all_co = co
        return ob

    def shape_key(self, name, fn):
        """fn(co (N,3), tags) -> new co"""
        ob = self.ob
        if ob.data.shape_keys is None:
            ob.shape_key_add(name="Basis")
        sk = ob.shape_key_add(name=name)
        new = fn(self.all_co.copy(), np.array(self.tags))
        sk.data.foreach_set("co", new.astype(np.float32).reshape(-1))


DARK = (0.16, 0.10, 0.09)
LASH = (0.13, 0.08, 0.07)
WHITE = (0.98, 0.97, 0.95)
MOUTH = (0.48, 0.20, 0.20)


def build_features(shape):
    s = SHAPES[shape]
    dx, ez, k = s["eye_dx"], s["eye_z"], s["eye_s"]
    eyes = FeatureMesh(shape)
    for side in (1, -1):
        cx = side * dx
        tag = "L" if side > 0 else "R"
        rx, rz = 0.044 * k, 0.054 * k
        # sclera (slightly shaded at the top, under the lid)
        sh = lambda xz, cz=ez, rz=rz: 1.0 - 0.18 * np.clip((xz[:, 1] - cz) / rz, 0, 1)
        v, f = ellipse_patch(cx, ez, rx, rz, rings=4, segs=28)
        eyes.add(v, f, 0.0025, "fixed_white", WHITE, tag, sh)
        # iris: big, looking slightly inward
        icx, icz = cx - side * 0.004, ez - 0.004
        irx, irz = 0.036 * k, 0.045 * k

        def iris_shade(xz, icx=icx, icz=icz, irx=irx, irz=irz):
            r = np.sqrt(((xz[:, 0] - icx) / irx) ** 2 + ((xz[:, 1] - icz) / irz) ** 2)
            top = np.clip((xz[:, 1] - icz) / irz, 0, 1)
            bottom = np.clip((icz - xz[:, 1]) / irz, 0, 1)
            return (0.62 + 0.38 * np.clip(1.25 - r, 0, 1)) * (1 - 0.35 * top) * (1 + 0.35 * bottom)
        v, f = ellipse_patch(icx, icz, irx, irz, rings=5, segs=28)
        eyes.add(v, f, 0.0042, "eye", (1, 1, 1), tag, iris_shade)
        v, f = ellipse_patch(icx, icz + 0.002, 0.016 * k, 0.021 * k, rings=2, segs=20)
        eyes.add(v, f, 0.0058, "fixed_pupil", DARK, tag)
        v, f = ellipse_patch(icx + side * 0.011 * k, icz + 0.016 * k, 0.0105 * k, 0.012 * k, rings=2, segs=16)
        eyes.add(v, f, 0.0072, "fixed_shine", (1, 1, 1), tag)
        v, f = ellipse_patch(icx - side * 0.010 * k, icz - 0.018 * k, 0.005 * k, 0.005 * k, rings=1, segs=12)
        eyes.add(v, f, 0.0072, "fixed_shine", (1, 1, 1), tag)
        # upper lash line hugging the top of the eye with an outer flick
        tt = np.linspace(np.pi * 0.98, np.pi * 0.02, 22) if side > 0 else np.linspace(np.pi * 0.02, np.pi * 0.98, 22)
        pts = np.stack([cx + np.cos(tt) * rx * 1.04, ez + np.sin(tt) * rz * 1.02 - 0.002], 1)
        w = 0.006 + 0.011 * np.sin(np.linspace(0, np.pi, 22)) ** 0.6
        outer = np.argmax(pts[:, 0] * side)
        flick_dir = np.array([side * 1.0, 0.7]) * 0.016
        if outer == len(pts) - 1:
            pts = np.vstack([pts, pts[-1] + flick_dir])
            w = np.append(w, 0.003)
        else:
            pts = np.vstack([pts[0] + flick_dir, pts])
            w = np.insert(w, 0, 0.003)
        v, f = strip(pts, w, rows=3)
        eyes.add(v, f, 0.0078, "fixed_lash", LASH, tag + "lash")
    ob_eyes = eyes.build("Eyes")
    centres = {"L": (dx, ez), "R": (-dx, ez)}

    def blink(co, tags):
        out = co.copy()
        for side, (cx, cz) in centres.items():
            m = np.char.startswith(tags.astype(str), side)
            # collapse onto a gentle downward arc just below the centre
            x = co[m, 0] - cx
            zc = cz - 0.012 - 0.004 * (1 - (x / (0.045 * k)) ** 2)
            out[m, 2] = zc + (co[m, 2] - cz) * 0.06
            out[m, 1] = co[m, 1] - 0.002
        return out

    def happy(co, tags):
        out = co.copy()
        for side, (cx, cz) in centres.items():
            m = np.char.startswith(tags.astype(str), side)
            x = co[m, 0] - cx
            zc = cz - 0.004 + 0.016 * (1 - (x / (0.045 * k)) ** 2)
            out[m, 2] = zc + (co[m, 2] - cz) * 0.08
        return out

    eyes.shape_key("blink", blink)
    eyes.shape_key("happy", happy)

    brows = FeatureMesh(shape)
    for side in (1, -1):
        cx = side * dx
        p = bez((cx - side * 0.038, ez + 0.068 * k), (cx + side * 0.005, ez + 0.092 * k), (cx + side * 0.048, ez + 0.072 * k), 14)
        w = 0.016 * np.sin(np.linspace(0.25, np.pi - 0.5, 14)) + 0.004
        v, f = strip(p, w, rows=3)
        brows.add(v, f, 0.004, "hair", (0.75, 0.75, 0.75), "L" if side > 0 else "R")
    ob_brows = brows.build("Brows")
    brows.shape_key("raise", lambda co, t: co + np.array([0, 0, 0.016], np.float32))

    def frown(co, tags):
        out = co.copy()
        inner = np.clip(1 - np.abs(np.abs(co[:, 0]) - (dx - 0.04)) / 0.09, 0, 1)
        out[:, 2] -= 0.014 * inner
        return out
    brows.shape_key("frown", frown)

    mouth = FeatureMesh(shape)
    mz = 1.352 if shape != "oval" else 1.345
    p = bez((-0.036, mz + 0.007), (0, mz - 0.014), (0.036, mz + 0.007), 16)
    w = 0.005 + 0.007 * np.sin(np.linspace(0, np.pi, 16))
    v, f = strip(p, w, rows=4)
    mouth.add(v, f, 0.003, "fixed_mouth", MOUTH, "m")
    ob_mouth = mouth.build("Mouth")

    def smile(co, tags):
        out = co.copy()
        x = co[:, 0] / 0.036
        out[:, 0] *= 1.18
        out[:, 2] += 0.008 * x * x
        return out

    def open_(co, tags):
        out = co.copy()
        x = np.clip(co[:, 0] / 0.036, -1, 1)
        below = co[:, 2] < (mz - 0.012 * (1 - x * x) + 0.006 * x * x)
        out[:, 2] -= np.where(below, 0.03 * (1 - x * x), 0.0)
        return out
    mouth.shape_key("smile", smile)
    mouth.shape_key("open", open_)
    return [ob_eyes, ob_brows, ob_mouth]


def build(shape):
    arm = cc.new_scene()
    head = cc.sdf_to_mesh("Head", lambda P: head_sdf(P, shape), (-0.33, -0.33, 1.2), (0.33, 0.30, 1.80),
                          voxel=0.0045, target_faces=5200)
    cc.set_material(head, "skin")

    def blush(co, nn):
        m = np.ones((len(co), 3), np.float32)
        for sx in (1, -1):
            c = np.array([sx * 0.125, -0.21, 1.392])
            d = np.sqrt(((co[:, 0] - c[0]) / 0.055) ** 2 + ((co[:, 2] - c[2]) / 0.032) ** 2 + ((co[:, 1] - c[1]) / 0.08) ** 2)
            w = np.clip(1 - d, 0, 1) ** 1.2 * 0.22
            m *= np.stack([1 - w * 0.02, 1 - w * 0.95, 1 - w * 0.7], 1)
        # inner ear warmth
        e = np.clip(1 - np.abs(np.abs(co[:, 0]) - 0.27) / 0.03, 0, 1) * (np.abs(co[:, 2] - 1.46) < 0.05)
        m *= (1 - 0.15 * e)[:, None]
        return m

    cc.shade_colors(head, ao=0.4, grad=(0.92, 1.0), zr=(1.25, 1.75), extra=blush)
    feats = build_features(shape)
    obs = [head] + feats
    for o in obs:
        cc.rigid(o, arm, "head")
    from mathutils import Matrix
    for o in obs:
        o.data.transform(Matrix.Translation((0, 0, HEAD_DZ)), shape_keys=True)
        o.data.update()
    cc.export_glb(f"{cc.OUT}/face/{shape}.glb", arm, obs)
    print("face", shape, "tris", cc.mesh_stats(obs))


import bpy  # noqa: E402

if __name__ == "__main__":
    for sh in (sys.argv[1:] or list(SHAPES)):
        build(sh)
    cc.finish()
