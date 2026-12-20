"""Hearthvale Eye & Face kit (v2 humanoid heads).  Owner: Eye & Face specialist.

Builds, FITTED to Character art's current v2 head (MakeHuman CC0 base, tools/charart/mhbody.py):
  * head stylisation shape keys (hv_cranium, hv_jaw, hv_eyes, hv_lips) that are baked into the delivered head,
  * per eye: eyeball (sclera + concave iris disc + cornea shell + 2 catch-light decals) rigid to LeftEye/RightEye,
    upper/lower lid shells that wrap the eyeball (blink key), lid-shadow card, bold liner strip with an outward
    flick, alpha lash cards, subtle lower lash line,
  * tapered alpha brows (raise / furrow keys),
  * face overlays: FacePaint (blush, nose tip, lid tint, soft highlights) and Lips (cupid's-bow alpha shape + gloss),
  * expression keys on the head + overlays: smile, soft_smile, open, O, E (lids: blink, smile).

Every function works in eye-local angles so the kit re-fits to any head given the eyeball centre/radius.
Blender coords: Z up, character faces -Y.  See assets/custom/characters/v2/kits/README.md.
"""
import os
import sys
import math
import numpy as np
import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
ROOT = "/home/claude/hearthvale"
KITS = ROOT + "/assets/custom/characters/v2/kits"
EYE_T = KITS + "/eyes/textures"
FACE_T = KITS + "/face/textures"

D2R = math.pi / 180

# ------------------------------------------------------------------------------------------------ parameters
EYE = dict(
    R=0.0300,          # eyeball radius (m)
    iris=22.5,         # iris angular radius (deg)  -> iris ~60 % of the opening width
    A_in=37.0, A_out=41.0,   # opening half-widths (deg) towards the nose / the temple
    b_in=-3.0, b_out=5.0,    # corner heights (deg): outer corner lifted = gentle almond tilt
    Hu=18.0, Hl=21.0,        # upper / lower lid heights above/below the corner line (deg)
    pu=0.80, pl=1.18,        # peak position shaping (upper peak slightly inward, lower slightly outward)
    th_u=0.085, th_l=0.050,  # lid margin thickness as a fraction of R (upper ~2.5 mm, lower ~1.5 mm)
    crease=7.0, under=3.5, corner=5.0,   # skin rim offsets beyond the lid margins (deg)
    rim_u=1.095, rim_l=1.065,            # skin rim radius (x R): upper crease depth / flush lower lid
)
FACE = dict(cranium=0.065, forehead=0.004, jaw=0.085, chin_up=0.003, chin_fwd=0.0015, cheeks=0.0022,
            mouth_w=1.14, lips_v=1.22, lips_fwd=0.0016, corners=0.0018)


def sstep(e0, e1, x):
    t = np.clip((np.asarray(x, np.float64) - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------------------------------------ eye frame
class EyeFrame:
    def __init__(self, C, side, p=EYE):
        self.C = np.asarray(C, np.float64)
        self.side = side
        self.sx = 1.0 if side == "Left" else -1.0
        self.out = np.array([self.sx, 0, 0.0])
        self.fwd = np.array([0, -1.0, 0])
        self.up = np.array([0, 0, 1.0])
        self.p = p
        self.R = p["R"]

    def dir(self, a, b):
        a = np.asarray(a) * D2R
        b = np.asarray(b) * D2R
        return (np.sin(a) * np.cos(b))[..., None] * self.out + (np.cos(a) * np.cos(b))[..., None] * self.fwd + \
            np.sin(b)[..., None] * self.up

    def pt(self, a, b, r):
        return self.C + self.dir(a, b) * (np.asarray(r)[..., None] * self.R)

    def ab(self, P):
        q = np.asarray(P) - self.C
        d = np.linalg.norm(q, axis=-1)
        n = q / np.maximum(d, 1e-9)[..., None]
        xo, yf, zu = n @ self.out, n @ self.fwd, n @ self.up
        a = np.degrees(np.arctan2(xo, yf))
        b = np.degrees(np.arcsin(np.clip(zu, -1, 1)))
        return a, b, d / self.R, yf

    # lid margin curves, t in [0, 1] inner corner -> outer corner
    def a_of_t(self, t, ext=0.0):
        p = self.p
        return -(p["A_in"] + ext) + np.asarray(t) * (p["A_in"] + p["A_out"] + 2 * ext)

    def t_of_a(self, a, ext=0.0):
        p = self.p
        return (np.asarray(a) + p["A_in"] + ext) / (p["A_in"] + p["A_out"] + 2 * ext)

    def base(self, t):
        p = self.p
        return p["b_in"] + (p["b_out"] - p["b_in"]) * np.asarray(t)

    def su(self, t):
        t = np.clip(t, 0, 1)
        return np.sin(np.pi * t ** self.p["pu"]) ** 0.72

    def sl(self, t):
        t = np.clip(t, 0, 1)
        return np.sin(np.pi * t ** self.p["pl"]) ** 0.85

    def upper(self, t, extra=0.0):
        return self.base(t) + (self.p["Hu"] + extra) * self.su(t)

    def lower(self, t, extra=0.0):
        return self.base(t) - (self.p["Hl"] + extra) * self.sl(t)

    def rim(self, a):
        """skin rim curves (upper, lower) at azimuth a (deg) and the inside measure helper."""
        p = self.p
        tr = self.t_of_a(a, p["corner"])
        return self.upper(tr, p["crease"]), self.lower(tr, p["under"]), tr


# ------------------------------------------------------------------------------------------------ mesh helpers
def mesh_obj(name, verts, faces, uvs=None, mats=None, mat_idx=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, v)) for v in verts], [], [tuple(map(int, f)) for f in faces])
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if uvs is not None:
        uv = me.uv_layers.new(name="UVMap")
        li = np.zeros(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", li)
        uv.data.foreach_set("uv", np.asarray(uvs, np.float32)[li].reshape(-1))
    for m in mats or []:
        me.materials.append(m)
    if mat_idx is not None:
        me.polygons.foreach_set("material_index", np.asarray(mat_idx, np.int32))
    if smooth:
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    me.update()
    return o


def grid_faces(nu, nv, flip=False, off=0):
    f = []
    for j in range(nv - 1):
        for i in range(nu - 1):
            a = off + j * nu + i
            q = (a, a + 1, a + nu + 1, a + nu)
            f.append(q[::-1] if flip else q)
    return f


def add_key(o, name, co):
    if o.data.shape_keys is None:
        o.shape_key_add(name="Basis", from_mix=False)
    k = o.shape_key_add(name=name, from_mix=False)
    k.data.foreach_set("co", np.asarray(co, np.float32).reshape(-1))
    return k


def vco(o):
    a = np.zeros(len(o.data.vertices) * 3, np.float32)
    o.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3).astype(np.float64)


def set_co(o, co):
    o.data.vertices.foreach_set("co", np.asarray(co, np.float32).reshape(-1))
    o.data.update()


def vnormals_of(co, faces):
    n = np.zeros_like(co)
    for f in faces:
        f = list(f)
        pts = co[f]
        fn = np.cross(pts[1] - pts[0], pts[2] - pts[0])
        if len(f) == 4:
            fn = fn + np.cross(pts[2] - pts[0], pts[3] - pts[0])
        n[f] += fn
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def poly_array(o):
    return [tuple(p.vertices) for p in o.data.polygons]


def rigid_to(o, arm, bone):
    o.parent = arm
    o.matrix_parent_inverse = arm.matrix_world.inverted()
    m = o.modifiers.new("Armature", "ARMATURE")
    m.object = arm
    for b in arm.data.bones:
        if b.use_deform and b.name not in o.vertex_groups:
            o.vertex_groups.new(name=b.name)
    o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")


# ------------------------------------------------------------------------------------------------ landmarks
def landmarks(arm, body, build):
    """Eye centres from the cached MakeHuman helper eyes (fit: eyeball front = current eye front), mouth from the
    lips faces, head pivot from the Head bone."""
    import pickle
    ex = pickle.load(open(f"{ROOT}/tools/charart/cache/v2_{build}_extra.pkl", "rb"))
    eyes = {}
    for side, c, rr in ex["eyes"]:
        front_y = c[1] - rr[1]
        C = np.array([c[0], front_y + EYE["R"], c[2]])
        eyes[side] = C
    co = vco(body)
    mats = [m.name.split(".")[0] for m in body.data.materials]
    lips = []
    if "lips" in mats:
        li = mats.index("lips")
        for p in body.data.polygons:
            if p.material_index == li:
                lips.extend(p.vertices)
    if lips:
        L = co[sorted(set(lips))]
        mouth = np.array([0.0, L[:, 1].min(), (L[:, 2].max() + L[:, 2].min()) / 2])
    else:
        J = ex["joints"]
        import mhbase as M
        sk = M.skeleton()
        jp = lambda b: J[sk["bones"][b]["head"]]
        mouth = np.array([0.0, jp("oris01")[1], (jp("oris01")[2] + jp("oris05")[2]) / 2])
    head = np.array(arm.data.bones["Head"].head_local)
    jaw = np.array(arm.data.bones["Jaw"].head_local)
    return dict(eyes=eyes, mouth=mouth, head=head, jaw=jaw)


def find_mouth_line(co, mouth, faces=None):
    """Mouth slit height: on the midline front profile, the most recessed point between the two lip bulges
    (only vertices visible from the front count, so the mouth interior is ignored)."""
    m = (np.abs(co[:, 0]) < 0.0035) & (np.abs(co[:, 2] - mouth[2]) < 0.02) & (co[:, 1] < mouth[1] + 0.02)
    if faces is not None:
        bvh = BVHTree.FromPolygons([tuple(v) for v in co], faces)
        for i in np.nonzero(m)[0]:
            if bvh.ray_cast(Vector(co[i]) + Vector((0, -0.0003, 0)), Vector((0, -1, 0)), 0.1)[0] is not None:
                m[i] = False
    P = co[m]
    zs = np.arange(mouth[2] - 0.016, mouth[2] + 0.016, 0.0006)
    prof = np.full(len(zs), np.nan)
    for i, z in enumerate(zs):
        s = P[np.abs(P[:, 2] - z) < 0.0009]
        if len(s):
            prof[i] = s[:, 1].min()
    ok = ~np.isnan(prof)
    prof = np.interp(np.arange(len(zs)), np.nonzero(ok)[0], prof[ok])
    lo = np.argmin(np.where(zs < mouth[2] + 0.002, prof, 9))         # lower-lip bulge (front-most)
    hi = np.argmin(np.where(zs > zs[lo] + 0.004, prof, 9))           # upper-lip bulge
    k = lo + int(np.argmax(prof[lo:hi + 1]))
    out = mouth.copy()
    out[2] = zs[k]
    out[1] = min(prof[lo], prof[hi])
    return out


# ------------------------------------------------------------------------------------------------ head keys
def stylise_deltas(co, L, f=FACE):
    """Returns {key: delta (N,3)} for the head stylisation set (eye socket handled by socket_delta)."""
    out = {}
    eyez = (L["eyes"]["Left"][2] + L["eyes"]["Right"][2]) / 2
    hc = L["head"]
    mo = L["mouth"]
    # hv_cranium: rounder, larger cranium (only above the brows) + forehead forward
    c0 = np.array([0.0, hc[1] + 0.015, eyez + 0.01])
    w = sstep(eyez + 0.035, eyez + 0.11, co[:, 2]) * sstep(hc[2] - 0.2, hc[2] - 0.1, co[:, 2])
    d = (co - c0) * (f["cranium"] * w)[:, None]
    fw = sstep(eyez + 0.03, eyez + 0.07, co[:, 2]) * (1 - sstep(eyez + 0.10, eyez + 0.16, co[:, 2])) * sstep(-0.10, -0.15, co[:, 1])
    d[:, 1] -= f["forehead"] * fw
    out["hv_cranium"] = d
    # hv_jaw: softer, narrower jaw + small chin (shorter lower face, chin a touch forward)
    d = np.zeros_like(co)
    lowf = sstep(mo[2] + 0.025, mo[2] - 0.02, co[:, 2]) * sstep(mo[2] - 0.11, mo[2] - 0.06, co[:, 2]) * (co[:, 1] < hc[1] + 0.03)
    d[:, 0] -= co[:, 0] * f["jaw"] * lowf
    chin = sstep(mo[2] - 0.012, mo[2] - 0.045, co[:, 2]) * lowf
    d[:, 2] += f["chin_up"] * chin
    d[:, 1] -= f["chin_fwd"] * chin * sstep(-0.10, -0.15, co[:, 1])
    # cheek apples: up + out, soft
    for sx in (1, -1):
        ck = np.array([sx * 0.047, L["eyes"]["Left"][1] - 0.022, eyez - 0.038])
        wc = np.exp(-np.sum(((co - ck) / np.array([0.024, 0.03, 0.02])) ** 2, axis=1))
        n = co - np.array([0, hc[1], eyez - 0.03])
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        d += n * (f["cheeks"] * wc)[:, None]
        d[:, 2] += 0.0012 * wc
    out["hv_jaw"] = d
    # hv_lips: wider mouth (to the inner-iris line), fuller lips, cupid's-bow peaks, corners lifted (soft smile rest)
    d = np.zeros_like(co)
    reg = np.exp(-(((co[:, 0]) / 0.034) ** 2 + ((co[:, 2] - mo[2]) / 0.02) ** 2) ** 1.5) * (co[:, 1] < mo[1] + 0.03)
    d[:, 0] += co[:, 0] * (f["mouth_w"] - 1) * reg
    lipw = np.exp(-(((co[:, 0]) / 0.026) ** 2 + ((co[:, 2] - mo[2]) / 0.012) ** 2) ** 2) * (co[:, 1] < mo[1] + 0.02)
    d[:, 2] += (co[:, 2] - mo[2]) * (f["lips_v"] - 1) * lipw
    d[:, 1] -= f["lips_fwd"] * lipw
    bow = sum(np.exp(-(((co[:, 0] - s * 0.0058) / 0.004) ** 2 + ((co[:, 2] - mo[2] - 0.007) / 0.004) ** 2)) for s in (1, -1))
    d[:, 1] -= 0.0007 * bow
    for sx in (1, -1):
        cp = np.array([sx * 0.026, mo[1] + 0.006, mo[2]])
        wc = np.exp(-np.sum(((co - cp) / np.array([0.009, 0.012, 0.007])) ** 2, axis=1))
        d[:, 2] += f["corners"] * wc
        d[:, 1] += 0.0008 * wc
    out["hv_lips"] = d
    return out


def rim_radius(F, psi, ac, bc):
    """Angular distance from the opening centre (ac, bc) to the kit's skin rim along direction psi (radians)."""
    out = np.zeros_like(psi)
    s = np.linspace(0, 70, 281)
    for i, ps in enumerate(psi):
        aa = ac + s * np.cos(ps)
        bb = bc + s * np.sin(ps)
        ru, rl, tr = F.rim(aa)
        m = np.minimum(np.minimum(ru - bb, bb - rl), np.minimum(tr, 1 - tr) * 90)
        k = np.argmax(m < 0)
        out[i] = s[k]
    return out


def socket_delta(co, frames, nsec=36):
    """hv_eyes: remaps the head's eye opening onto the kit's skin rim. Skin round each eye is re-spread in angle (the old
    opening edge lands exactly on the kit rim, everything out to ~18 deg beyond blends back to the original), the rim is
    set to rim_u/rim_l x R (soft upper crease, flush lower lid) and skin inside the rim tucks behind the eyeball."""
    d = np.zeros_like(co)
    for F in frames:
        p = F.p
        a, b, r, yf = F.ab(co)
        ac = (p["A_out"] - p["A_in"]) / 2
        bc = (p["b_in"] + p["b_out"]) / 2
        rho = np.hypot(a - ac, b - bc)
        psi = np.arctan2(b - bc, a - ac)
        near = (r < 1.75) & (yf > 0.05) & (rho < 75)
        # old opening edge per sector: smallest angular radius of skin lying outside the eyeball
        sec = ((psi + np.pi) / (2 * np.pi) * nsec).astype(int) % nsec
        rho0 = np.full(nsec, np.nan)
        for k in range(nsec):
            m = near & (sec == k) & (r > 0.985)
            if m.any():
                rho0[k] = np.percentile(rho[m], 2)
        good = ~np.isnan(rho0)
        idx = np.arange(nsec)
        rho0 = np.interp(idx, idx[good], rho0[good], period=nsec)
        rho0 = (np.roll(rho0, 1) + 2 * rho0 + np.roll(rho0, -1)) / 4          # smooth
        cen = (idx + 0.5) / nsec * 2 * np.pi - np.pi
        rho1 = rim_radius(F, cen, ac, bc)
        rho1 = (np.roll(rho1, 1) + 2 * rho1 + np.roll(rho1, -1)) / 4
        # per-vertex (circular interpolation)
        fpos = (psi + np.pi) / (2 * np.pi) * nsec - 0.5
        R0 = np.interp(fpos, idx, rho0, period=nsec)
        R1 = np.interp(fpos, idx, rho1, period=nsec)
        Rout = np.maximum(R0, R1) + 12
        new_rho = np.where(rho < R0, rho * R1 / np.maximum(R0, 1e-3), R1 + (rho - R0) * (Rout - R1) / np.maximum(Rout - R0, 1e-3))
        new_rho = np.where(rho < Rout, new_rho, rho)
        upper = np.sin(psi) > 0
        rim_r = np.where(upper, p["rim_u"], p["rim_l"])
        # radial target: at the rim = rim_r, blending back to the original radius 12 deg outside; inside = tucked
        k = sstep(0, 12, new_rho - R1)
        tgt = np.where(new_rho < R1 - 0.4, np.minimum(r, 0.92), rim_r + (np.maximum(r, rim_r + 0.02) - rim_r) * k)
        cup = r < 0.985                                     # the old socket cup stays hidden behind the eyeball
        tgt = np.where(cup, np.minimum(r, 0.92), tgt)
        fade = sstep(Rout - 7, Rout, rho)
        tgt = tgt * (1 - fade) + r * fade
        sel = near & (rho < Rout)
        na = ac + new_rho * np.cos(psi)
        nb = bc + new_rho * np.sin(psi)
        newp = F.pt(na[sel], nb[sel], tgt[sel])
        d[sel] += newp - co[sel]
    return d


def laplacian_smooth_delta(co, faces, delta, mask, iters=4, lam=0.5):
    """Smooth the *result* positions inside mask (keeps the kit's rim tidy on irregular MakeHuman topology)."""
    n = len(co)
    nb = [[] for _ in range(n)]
    for f in faces:
        for i in range(len(f)):
            a, b = f[i], f[(i + 1) % len(f)]
            nb[a].append(b)
            nb[b].append(a)
    idx = np.nonzero(mask)[0]
    P = co + delta
    for _ in range(iters):
        Q = P.copy()
        for i in idx:
            if nb[i]:
                Q[i] = P[i] + lam * (P[nb[i]].mean(0) - P[i])
        P = Q
    return P - co


# ------------------------------------------------------------------------------------------------ eyes
def build_eyeball(F, mats):
    """Sphere (pole forward) with a concave iris bowl, sclera/iris materials and UVs (iris: planar disc, sclera: angles)."""
    p = F.p
    R = F.R
    nu, nv = 48, 34
    th = np.linspace(0, 178, nv) * D2R      # from the front pole
    ph = np.linspace(0, 2 * np.pi, nu, endpoint=False)
    TH, PH = np.meshgrid(th, ph, indexing="ij")
    iris = p["iris"] * D2R
    # concave iris: radius dips towards the centre (lens look under the cornea)
    rr = np.ones_like(TH)
    k = TH < iris
    rr[k] = 1.0 - 0.045 * (1 - (TH[k] / iris) ** 2) ** 1.5    # gently concave disc (lens look), no step at the limbus
    rr = np.where(k, rr, 1.0)
    xo = np.sin(TH) * np.cos(PH)
    zu = np.sin(TH) * np.sin(PH)
    yf = np.cos(TH)
    n = xo[..., None] * F.out + yf[..., None] * F.fwd + zu[..., None] * F.up
    V = (F.C + n * (rr[..., None] * R)).reshape(-1, 3)
    faces = []
    for j in range(nv - 1):
        for i in range(nu):
            a = j * nu + i
            b = j * nu + (i + 1) % nu
            faces.append((a, b, b + nu, a + nu) if F.sx > 0 else (a, a + nu, b + nu, b))
    # front pole cap
    V = np.vstack([V, F.C + F.fwd * R * (1.0 - 0.045)])
    pole = len(V) - 1
    for i in range(nu):
        a, b = i, (i + 1) % nu
        faces.append((pole, b, a) if F.sx > 0 else (pole, a, b))
    # UVs: iris planar over the disc (covers 1.08 iris radii), sclera = angle map
    q = V - F.C
    lx, lz = q @ F.out * F.sx, q @ F.up      # world-x-consistent so both irises share orientation
    ir = R * math.sin(iris) * 1.08
    uv = np.stack([0.5 + 0.5 * lx / ir, 0.5 + 0.5 * lz / ir], 1)
    a, b, _, _ = F.ab(V)
    uvs = np.stack([0.5 + 0.5 * np.clip(a / 90, -1, 1), 0.5 + 0.5 * np.clip(b / 90, -1, 1)], 1)
    TH_all = np.append(TH.reshape(-1), 0.0)
    fi = []
    for f in faces:
        fi.append(1 if np.mean(TH_all[list(f)]) < iris else 0)
    # per-loop UVs differ by material: use iris planar UV for iris faces' verts, sclera map otherwise (iris ring verts shared:
    # duplicate them so the seam is clean)
    V2, UV2, F2 = list(V), list(uvs), []
    ring_dup = {}
    for f, m in zip(faces, fi):
        nf = []
        for vi in f:
            if m == 1:
                if vi not in ring_dup:
                    ring_dup[vi] = len(V2)
                    V2.append(V[vi])
                    UV2.append(uv[vi])
                nf.append(ring_dup[vi])
            else:
                nf.append(vi)
        F2.append(nf)
    o = mesh_obj("Eye" + F.side, np.array(V2), F2, np.array(UV2), mats, fi)
    return o


def build_cornea(F, mat):
    p = F.p
    R = F.R
    iris = p["iris"]
    nu, nv = 48, 20
    th = np.linspace(0, 72, nv)
    ph = np.linspace(0, 2 * np.pi, nu, endpoint=False)
    TH, PH = np.meshgrid(th, ph, indexing="ij")
    dome = 0.03 * sstep(iris + 9, iris - 6, TH) ** 1.2
    rr = 1.008 + dome
    t = TH * D2R
    n = (np.sin(t) * np.cos(PH))[..., None] * F.out + np.cos(t)[..., None] * F.fwd + (np.sin(t) * np.sin(PH))[..., None] * F.up
    V = (F.C + n * (rr[..., None] * R)).reshape(-1, 3)
    faces = []
    for j in range(nv - 1):
        for i in range(nu):
            a = j * nu + i
            b = j * nu + (i + 1) % nu
            faces.append((a, b, b + nu, a + nu) if F.sx > 0 else (a, a + nu, b + nu, b))
    q = V - F.C
    uv = np.stack([0.5 + 0.5 * (q @ F.out) * F.sx / R, 0.5 + 0.5 * (q @ F.up) / R], 1)
    # drop the degenerate pole ring (all verts at the pole) -> merge later
    o = mesh_obj("Cornea" + F.side, V, faces, uv, [mat])
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bm.to_mesh(o.data)
    bm.free()
    return o


def build_catchlights(F, mats):
    """Two decals floating on the cornea: big rounded one upper-left (key side), small one lower-right (both eyes the same
    world side)."""
    p = F.p
    R = F.R
    iris = p["iris"]
    verts, faces, uvs, mi = [], [], [], []
    for k, (dx, dz, size) in enumerate(((-0.42, 0.40, 0.30), (0.40, -0.36, 0.13))):
        # world-x consistent: dx in iris radii along world +x
        ax = dx * iris * F.sx
        bz = dz * iris
        c = F.pt(ax, bz, 1.0 + 0.03 * float(sstep(iris + 9, iris - 6, math.hypot(ax, bz)) ** 1.2) + 0.012)
        nrm = (c - F.C) / np.linalg.norm(c - F.C)
        right = np.cross(F.up, nrm)
        right /= np.linalg.norm(right)
        upv = np.cross(nrm, right)
        s = size * R * math.sin(iris * D2R)
        base = len(verts)
        for (u, v) in ((0, 0), (1, 0), (1, 1), (0, 1)):
            verts.append(c + right * (u - 0.5) * 2 * s + upv * (v - 0.5) * 2 * s)
            uvs.append((u, v))
        faces.append((base, base + 1, base + 2, base + 3))
        mi.append(k)
    o = mesh_obj("Catchlights" + F.side, verts, faces, uvs, mats, mi, smooth=False)
    # face the decal away from the eyeball (normal outward)
    me = o.data
    me.polygons[0].flip() if (np.array(me.polygons[0].normal) @ (np.array(me.polygons[0].center) - F.C)) < 0 else None
    me.polygons[1].flip() if (np.array(me.polygons[1].normal) @ (np.array(me.polygons[1].center) - F.C)) < 0 else None
    return o


def lid_shell(F, which, margin_fn, nu=64, nv=9):
    """Upper/lower lid shell grid: rolled margin -> skin rim (tucked under the head skin). Returns verts (rows), uvs."""
    p = F.p
    ts = np.linspace(-0.45, 1.2, nu)
    a = F.a_of_t(ts)
    sgn = 1.0 if which == "upper" else -1.0
    bm_ = margin_fn(ts)
    ru, rl, _ = F.rim(a)
    beyond = np.clip(np.maximum(-ts / 2.25, ts - 1), 0, None) / 0.2
    cornerness = 1 - (F.su(ts) if which == "upper" else F.sl(ts))
    brim = (ru if which == "upper" else rl) + sgn * (4.0 + 12.0 * beyond + 9.0 * cornerness)
    s = F.su(ts) if which == "upper" else F.sl(ts)
    th = (p["th_u"] if which == "upper" else p["th_l"]) * (0.35 + 0.65 * s)
    rimr = p["rim_u"] if which == "upper" else p["rim_l"]
    rows = []
    # rolled margin rows (towards the pupil): inner edge touches the eyeball
    rows.append((bm_ - sgn * 1.15, np.full_like(ts, 1.006)))
    rows.append((bm_ - sgn * 0.95, 1.0 + th * 0.45))
    rows.append((bm_ - sgn * 0.45, 1.0 + th * 0.88))
    for j in range(nv):
        v = j / (nv - 1)
        b = bm_ + (brim - bm_) * v ** 0.85
        r = (1.0 + th) * (1 - v) + (rimr - (0.022 if which == "upper" else 0.014)) * v + (0.008 if which == "upper" else 0.004) * np.sin(np.pi * v) \
            + (0.004 * beyond * v if which == "upper" else 0)
        rows.append((b, r))
    V = np.concatenate([F.pt(a, b, r) for b, r in rows])
    U = np.concatenate([np.stack([ts, np.full_like(ts, k / (len(rows) - 1))], 1) for k in range(len(rows))])
    return V, U, len(ts), len(rows)


def lid_colors(F, V, which, nu, nr):
    """Vertex colour (COLOR_0 'Col'): warm rose lid tint near the margin, darker inside the crease, soft corner shading."""
    col = np.ones((len(V), 3))
    vv = np.repeat(np.arange(nr), nu) / (nr - 1)
    tt = np.tile(np.linspace(-0.45, 1.2, nu), nr)
    if which == "upper":
        tint = np.array([0.90, 0.72, 0.74])
        w = (1 - sstep(0.15, 0.9, vv)) * 0.55 + 0.25
    else:
        tint = np.array([0.95, 0.80, 0.80])
        w = (1 - sstep(0.1, 0.8, vv)) * 0.35
    col = col * (1 - w[:, None]) + tint * w[:, None]
    margin = vv < 0.2
    col[margin] *= 0.92
    corner = sstep(0.12, 0.0, tt) + sstep(0.88, 1.0, tt)
    col *= (1 - 0.12 * corner)[:, None]
    car = sstep(0.06, -0.06, tt) * (1 - sstep(0.0, 0.5, vv))          # pink inner corner (caruncle)
    col = col * (1 - 0.6 * car[:, None]) + np.array([0.85, 0.45, 0.48]) * 0.6 * car[:, None]
    return col


def set_col(o, col):
    me = o.data
    if "Col" in me.color_attributes:
        me.color_attributes.remove(me.color_attributes["Col"])
    a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.concatenate([col, np.ones((len(col), 1))], 1).astype(np.float32).reshape(-1))


def build_lids(F, skin_mat):
    p = F.p
    out = []
    for which in ("upper", "lower"):
        mfn = F.upper if which == "upper" else F.lower
        V, U, nu, nr = lid_shell(F, which, mfn)
        faces = grid_faces(nu, nr, flip=(which == "upper") ^ (F.sx < 0))
        o = mesh_obj(("LidUpper" if which == "upper" else "LidLower") + F.side, V, faces, U, [skin_mat])
        set_col(o, lid_colors(F, V, which, nu, nr))
        if which == "upper":
            # blink: margin comes down onto the lower lid margin (+0.8 deg overlap)
            Vb, _, _, _ = lid_shell(F, which, lambda t: F.lower(t) + 0.8 * F.sl(t) - 0.3)
            add_key(o, "blink", Vb)
            # smile: upper lid relaxes a touch (eyes soften)
            Vs, _, _, _ = lid_shell(F, which, lambda t: F.upper(t) - 2.5 * F.su(t))
            add_key(o, "smile", Vs)
            Vs, _, _, _ = lid_shell(F, which, lambda t: F.upper(t) - 1.2 * F.su(t))
            add_key(o, "soft_smile", Vs)
        else:
            Vb, _, _, _ = lid_shell(F, which, lambda t: F.lower(t) + 1.5 * F.sl(t))
            add_key(o, "blink", Vb)
            Vs, _, _, _ = lid_shell(F, which, lambda t: F.lower(t) + 5.0 * F.sl(t))
            add_key(o, "smile", Vs)
            Vs, _, _, _ = lid_shell(F, which, lambda t: F.lower(t) + 2.5 * F.sl(t))
            add_key(o, "soft_smile", Vs)
        out.append(o)
    return out


def liner_geo(F, mfn):
    """Bold upper liner on the lid's outer surface: thin at the inner corner, thick at the outer corner, then an outward
    flick (wing) rising past the corner. U along the lid, V across."""
    p = F.p
    n = 44
    ts = np.linspace(0.03, 1.0, n)
    a = F.a_of_t(ts)
    bm_ = mfn(ts)
    th = p["th_u"] * (0.35 + 0.65 * F.su(ts))
    w = 2.2 + 5.0 * ts ** 1.4                                   # width in degrees up the lid (bold)
    r0 = 1.0 + th + 0.006
    lo0 = F.pt(a, bm_ - 1.05, 1.0 + th * 0.5 + 0.004)        # wraps over the rolled lid margin
    lo = F.pt(a, bm_ + 0.1, r0)
    hi = F.pt(a, bm_ + w, r0 + 0.004)
    # wing: from the outer corner outwards and up, tapering to a point
    m = 9
    k = np.linspace(0, 1, m + 1)[1:]
    a_end = F.a_of_t(1.0)
    b_end = mfn(np.array([1.0]))[0]
    wa = a_end + k * 11.0
    wb = b_end + k * 5.0 + k ** 2 * 2.0
    ww = (2.2 + 5.0) * (1 - k) ** 0.9 + 0.2
    rw = 1.0 + p["th_u"] * 0.35 + 0.006 + k * 0.06
    lo_w = F.pt(wa, wb - 0.35 * (1 - k), rw)
    hi_w = F.pt(wa - k * 1.0, wb + ww * 0.55, rw + 0.004)
    lo0_w = F.pt(wa, wb - 0.6 * (1 - k), rw - 0.004)
    L0 = np.vstack([lo0, lo0_w])
    LO = np.vstack([lo, lo_w])
    HI = np.vstack([hi, hi_w])
    N = len(LO)
    V = np.vstack([L0, LO, HI])
    uu = np.linspace(0, 1, N)
    U = np.vstack([np.stack([uu, np.zeros(N)], 1), np.stack([uu, np.full(N, 0.12)], 1), np.stack([uu, np.ones(N)], 1)])
    return V, U, N


def build_liner(F, mat):
    V, U, N = liner_geo(F, F.upper)
    faces = grid_faces(N, 3, flip=(F.sx > 0))
    o = mesh_obj("Liner" + F.side, V, faces, U, [mat])
    add_key(o, "blink", liner_geo(F, lambda t: F.lower(t) + 0.8 * F.sl(t) - 0.3)[0])
    add_key(o, "smile", liner_geo(F, lambda t: F.upper(t) - 2.5 * F.su(t))[0])
    add_key(o, "soft_smile", liner_geo(F, lambda t: F.upper(t) - 1.2 * F.su(t))[0])
    return o


def lash_geo(F, mfn, blink=False):
    """6-7 overlapping alpha lash cards along the outer 3/4 of the upper margin, sweeping up and outward (flick),
    each with 3 rows so it curls."""
    p = F.p
    cards = [(0.16, 0.36, 0.55), (0.30, 0.50, 0.70), (0.44, 0.64, 0.85), (0.56, 0.76, 0.95), (0.68, 0.88, 1.05),
             (0.78, 0.98, 1.15), (0.88, 1.06, 1.2)]
    V, U, Fc = [], [], []
    for (t0, t1, L) in cards:
        ts = np.linspace(t0, min(t1, 1.06), 5)
        a = F.a_of_t(np.clip(ts, 0, 1.0)) + np.maximum(ts - 1.0, 0) * 60
        bm_ = mfn(np.clip(ts, 0, 1))
        th = p["th_u"] * (0.35 + 0.65 * F.su(np.clip(ts, 0, 1)))
        root = F.pt(a, bm_ + 0.2, 1.0 + th + 0.004)
        rn = (root - F.C) / np.linalg.norm(root - F.C, axis=1, keepdims=True)
        tm = np.clip((ts - 0.15) / 0.9, 0, 1)
        length = F.R * (0.16 + 0.12 * tm) * L
        upv = F.up if not blink else -F.up * 0.6 + F.fwd * 0.4
        outward = F.out * (0.15 + 0.85 * tm ** 1.5)[:, None]
        base = len(V)
        rows = 3
        for j in range(rows):
            s = j / (rows - 1)
            d1 = rn * 0.75 + upv * 0.35 + outward * 0.6
            d2 = rn * 0.25 + upv * 1.0 + outward * 0.75          # curl: tips turn upward
            dd = d1 * (1 - s) + d2 * s
            dd /= np.linalg.norm(dd, axis=1, keepdims=True)
            pos = root + dd * (length * s)[:, None] if j else root
            for i in range(len(ts)):
                V.append(pos[i] if j else root[i])
                U.append(((i / (len(ts) - 1)) * (t1 - t0) / 0.2 * 0.5 + t0, s))
        Fc += grid_faces(len(ts), rows, flip=(F.sx > 0), off=base)
    return np.array(V), np.array(U), Fc


def build_lashes(F, mat):
    V, U, Fc = lash_geo(F, F.upper)
    o = mesh_obj("Lashes" + F.side, V, Fc, U, [mat])
    add_key(o, "blink", lash_geo(F, lambda t: F.lower(t) + 0.8 * F.sl(t) - 0.3, blink=True)[0])
    add_key(o, "smile", lash_geo(F, lambda t: F.upper(t) - 2.5 * F.su(t))[0])
    add_key(o, "soft_smile", lash_geo(F, lambda t: F.upper(t) - 1.2 * F.su(t))[0])
    return o


def lower_lash_geo(F, mfn):
    p = F.p
    n = 24
    ts = np.linspace(0.40, 0.99, n)
    a = F.a_of_t(ts)
    bm_ = mfn(ts)
    th = p["th_l"] * (0.35 + 0.65 * F.sl(ts))
    w = 1.2 + 1.6 * ts
    top = F.pt(a, bm_ + 0.1, 1.0 + th + 0.003)
    bot = F.pt(a + 0.8 * ts, bm_ - w, 1.0 + th * 0.6 + 0.03)
    V = np.vstack([top, bot])
    uu = np.linspace(0, 1, n)
    U = np.vstack([np.stack([uu, np.zeros(n)], 1), np.stack([uu, np.ones(n)], 1)])
    return V, U, n


def build_lower_lash(F, mat):
    V, U, n = lower_lash_geo(F, F.lower)
    o = mesh_obj("LashLower" + F.side, V, grid_faces(n, 2, flip=(F.sx < 0)), U, [mat])
    add_key(o, "blink", lower_lash_geo(F, lambda t: F.lower(t) + 1.5 * F.sl(t))[0])
    add_key(o, "smile", lower_lash_geo(F, lambda t: F.lower(t) + 5.0 * F.sl(t))[0])
    add_key(o, "soft_smile", lower_lash_geo(F, lambda t: F.lower(t) + 2.5 * F.sl(t))[0])
    return o


def shadow_geo(F, mfn):
    n = 30
    ts = np.linspace(-0.02, 1.02, n)
    a = F.a_of_t(ts)
    bm_ = mfn(np.clip(ts, 0, 1))
    top = F.pt(a, bm_ + 0.5, 1.004)
    bot = F.pt(a, bm_ - 8.0, 1.004)
    V = np.vstack([bot, top])
    uu = np.linspace(0, 1, n)
    U = np.vstack([np.stack([uu, np.zeros(n)], 1), np.stack([uu, np.ones(n)], 1)])
    return V, U, n


def build_lid_shadow(F, mat):
    V, U, n = shadow_geo(F, F.upper)
    o = mesh_obj("LidShadow" + F.side, V, grid_faces(n, 2, flip=(F.sx > 0)), U, [mat])
    add_key(o, "blink", shadow_geo(F, lambda t: F.lower(t) + 0.8 * F.sl(t) - 0.3)[0])
    add_key(o, "smile", shadow_geo(F, lambda t: F.upper(t) - 2.5 * F.su(t))[0])
    add_key(o, "soft_smile", shadow_geo(F, lambda t: F.upper(t) - 1.2 * F.su(t))[0])
    return o


# ------------------------------------------------------------------------------------------------ brows
BROW = dict(x0=-0.80, x1=1.10, z_in=0.78, z_peak=1.00, z_tail=0.80, peak_t=0.60, w_in=0.44, w_tail=0.10)


def brow_curve(F, bvh, raise_=0.0, furrow=0.0, bp=BROW):
    R = F.R
    n = 36
    t = np.linspace(0, 1, n)
    x = F.C[0] + F.sx * R * (bp["x0"] + (bp["x1"] - bp["x0"]) * t)
    arch = np.where(t < bp["peak_t"], np.sin(0.5 * np.pi * t / bp["peak_t"]) ** 1.1,
                    np.cos(0.5 * np.pi * (t - bp["peak_t"]) / (1 - bp["peak_t"])) ** 1.3)
    zc = bp["z_in"] + (bp["z_tail"] - bp["z_in"]) * t
    z = F.C[2] + R * (zc + (bp["z_peak"] - (bp["z_in"] + bp["z_tail"]) / 2) * arch * 1.25)
    z += R * raise_ * (0.30 + 0.25 * arch + 0.15 * (1 - t))
    z -= R * furrow * 0.22 * (1 - t) ** 1.5
    z += R * furrow * 0.05 * t
    x -= F.sx * R * furrow * 0.10 * (1 - t) ** 2
    hw = R * (bp["w_in"] * (1 - t) ** 0.7 + bp["w_tail"] * t) * 0.5 + R * 0.05
    V, U = [], []
    for side in (-1, 1):
        for i in range(n):
            # gentle downward tilt of the strip at the inner end
            pt0 = Vector((x[i], F.C[1] - 0.2, z[i] + side * hw[i]))
            hit = bvh.ray_cast(pt0, Vector((0, 1, 0)))
            pos = np.array(hit[0]) if hit[0] else np.array([x[i], F.C[1] - 0.03, z[i] + side * hw[i]])
            nrm = np.array(hit[1]) if hit[1] else np.array([0, -1, 0])
            V.append(pos + nrm * 0.0016)
            U.append((t[i], 0.0 if side < 0 else 1.0))
    return np.array(V), np.array(U), n


def build_brows(frames, bvh, mat):
    obs = []
    for F in frames:
        V, U, n = brow_curve(F, bvh)
        o = mesh_obj("Brow" + F.side, V, grid_faces(n, 2, flip=(F.sx > 0)), U, [mat])
        add_key(o, "raise", brow_curve(F, bvh, raise_=1.0)[0])
        add_key(o, "furrow", brow_curve(F, bvh, furrow=1.0)[0])
        add_key(o, "smile", brow_curve(F, bvh, raise_=0.25)[0])
        add_key(o, "soft_smile", brow_curve(F, bvh, raise_=0.12)[0])
        obs.append(o)
    return obs


# ------------------------------------------------------------------------------------------------ mouth / expressions
def expression_deltas(co, L, jaw_w):
    """Expression keys (additive deltas on the stylised head). jaw_w = per-vertex jaw weight (lower lip + chin)."""
    mo = L["mouth"]
    eyez = L["eyes"]["Left"][2]
    pivot = L["jaw"] + np.array([0, 0.0, 0.0])
    front = (co[:, 1] < L["head"][1] - 0.02).astype(float)
    out = {}

    def corner_lift(up, back, outw, cheek, lipthin=0.0):
        d = np.zeros_like(co)
        for sx in (1, -1):
            cp = np.array([sx * 0.028, mo[1] + 0.007, mo[2]])
            w = np.exp(-np.sum(((co - cp) / np.array([0.014, 0.02, 0.011])) ** 2, axis=1)) * front
            d[:, 2] += up * w
            d[:, 1] += back * w
            d[:, 0] += sx * outw * w
            ck = np.array([sx * 0.045, mo[1] - 0.005, eyez - 0.042])
            wc = np.exp(-np.sum(((co - ck) / np.array([0.022, 0.03, 0.02])) ** 2, axis=1)) * front
            d[:, 2] += cheek * wc
            d[:, 1] -= cheek * 0.5 * wc
        # upper lip follows a bit (stretched smile), lower lip flattens
        lw = np.exp(-(((co[:, 0]) / 0.022) ** 2 + ((co[:, 2] - mo[2]) / 0.008) ** 2)) * front
        d[:, 2] += up * 0.25 * lw
        d[:, 1] += lipthin * lw
        return d
    out["smile"] = corner_lift(0.0050, 0.0030, 0.0030, 0.0028, 0.0008)
    out["soft_smile"] = corner_lift(0.0028, 0.0014, 0.0012, 0.0012, 0.0)

    def jaw_open(deg):
        a = math.radians(deg)
        q = co - pivot
        # rotate about the X axis (chin down + back)
        y = q[:, 1] * math.cos(a) - q[:, 2] * math.sin(a)
        z = q[:, 1] * math.sin(a) + q[:, 2] * math.cos(a)
        rot = np.stack([q[:, 0], y, z], 1) + pivot
        return (rot - co) * jaw_w[:, None]
    out["open"] = jaw_open(-14)
    # O: pucker - lips gather to the centre and push forward, small opening
    d = jaw_open(-7)
    lw = np.exp(-(((co[:, 0]) / 0.03) ** 2 + ((co[:, 2] - mo[2]) / 0.014) ** 2)) * front
    d[:, 0] -= co[:, 0] * 0.32 * lw
    d[:, 1] -= 0.0045 * lw * np.exp(-(co[:, 0] / 0.016) ** 2)
    out["O"] = d
    # E: wide, corners back, slight opening
    d = jaw_open(-5)
    lw = np.exp(-(((co[:, 0]) / 0.03) ** 2 + ((co[:, 2] - mo[2]) / 0.014) ** 2)) * front
    d[:, 0] += co[:, 0] * 0.16 * lw
    d[:, 1] += 0.0016 * lw * (np.abs(co[:, 0]) / 0.028)
    d += corner_lift(0.0012, 0.0010, 0.0, 0.0)
    out["E"] = d
    return out


def jaw_weights(body):
    """Lower-face weight from the MakeHuman 'Jaw' group (lower lip, chin), softened."""
    n = len(body.data.vertices)
    w = np.zeros(n)
    g = body.vertex_groups.get("Jaw")
    if g is None:
        return w
    gi = g.index
    for v in body.data.vertices:
        for e in v.groups:
            if e.group == gi:
                w[v.index] = e.weight
    return np.clip(w * 1.1, 0, 1)


# ------------------------------------------------------------------------------------------------ overlays
FACEPAINT_FRAME = dict(x0=-0.11, x1=0.11, z0=-0.13, z1=0.09)   # relative to the eye line (z) — must match paint.py
LIPS_FRAME = dict(half=0.035)


def overlay_from(body, co_def, keys, name, face_pred, uv_fn, offset, mat):
    """Copy the selected faces of the head (with every shape key) as a thin overlay shell pushed `offset` m out."""
    polys = [p for p in body.data.polygons if face_pred(np.array(p.center), np.array(p.normal))]
    used = sorted({v for p in polys for v in p.vertices})
    rm = {u: i for i, u in enumerate(used)}
    faces_all = [tuple(p.vertices) for p in body.data.polygons]
    nrm = vnormals_of(co_def, faces_all)
    V = co_def[used] + nrm[used] * offset
    F_ = [[rm[v] for v in p.vertices] for p in polys]
    uv = uv_fn(co_def[used])
    o = mesh_obj(name, V, F_, uv, [mat])
    for kname, dk in keys.items():
        add_key(o, kname, V + dk[used])
    o["src_verts"] = used
    return o, used


# ------------------------------------------------------------------------------------------------ materials (Cycles preview + glTF)
def img(path, non_color=False):
    im = bpy.data.images.load(path, check_existing=True)
    if non_color:
        im.colorspace_settings.name = "Non-Color"
    return im


def principled(name, base=(1, 1, 1), rough=0.6, tex=None, alpha_tex=False, vcol=False, emission=0.0, spec=0.5,
               sss=0.0, coat=0.0, transmission=0.0, ior=1.45, rough_tex=None, blend="BLEND", alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*base, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Specular IOR Level"].default_value = spec
    col_out = None
    if tex:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img(tex)
        col_out = t.outputs["Color"]
        if alpha_tex:
            nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    if vcol:
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        if col_out is not None:
            nt.links.new(col_out, mix.inputs[6])
        else:
            mix.inputs[6].default_value = (*base, 1)
        nt.links.new(vc.outputs["Color"], mix.inputs[7])
        col_out = mix.outputs[2]
    elif col_out is not None and base != (1, 1, 1):
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        nt.links.new(col_out, mix.inputs[6])
        mix.inputs[7].default_value = (*base, 1)
        col_out = mix.outputs[2]
    if col_out is not None:
        nt.links.new(col_out, b.inputs["Base Color"])
    if rough_tex:
        rt = nt.nodes.new("ShaderNodeTexImage")
        rt.image = img(rough_tex, True)
        nt.links.new(rt.outputs["Color"], b.inputs["Roughness"])
    if emission:
        b.inputs["Emission Color"].default_value = (1, 1, 1, 1)
        b.inputs["Emission Strength"].default_value = emission
        if tex:
            nt.links.new(nt.nodes["Image Texture"].outputs["Color"], b.inputs["Emission Color"])
    if sss:
        b.inputs["Subsurface Weight"].default_value = sss
        b.inputs["Subsurface Radius"].default_value = (1.0, 0.4, 0.25)
        b.inputs["Subsurface Scale"].default_value = 0.008
    if coat:
        b.inputs["Coat Weight"].default_value = coat
        b.inputs["Coat Roughness"].default_value = 0.08
    if transmission:
        b.inputs["Transmission Weight"].default_value = transmission
        b.inputs["IOR"].default_value = ior
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
    if alpha_tex or alpha < 1.0:
        m.blend_method = blend
        try:
            m.surface_render_method = "BLENDED" if blend == "BLEND" else "DITHERED"
        except Exception:
            pass
    m["slot"] = name
    return m


def kit_materials(skin=(0.93, 0.68, 0.55), hair=(0.30, 0.17, 0.10), iris="green"):
    M = {}
    M["skin"] = principled("skin", skin, 0.5, vcol=True, sss=0.25, spec=0.45)
    M["eye_sclera"] = principled("eye_sclera", (1, 1, 1), 0.25, tex=EYE_T + "/sclera.png", spec=0.3)
    M["eye"] = principled("eye", (1, 1, 1), 0.35, tex=EYE_T + f"/iris_{iris}.png", spec=0.2)
    M["eye_cornea"] = principled("eye_cornea", (1, 1, 1), 0.0, transmission=1.0, ior=1.12, spec=0.6, alpha=1.0)
    M["eye_catchlight"] = principled("eye_catchlight", (1, 1, 1), 0.5, tex=EYE_T + "/catchlight_big.png", alpha_tex=True,
                                     emission=2.5)
    M["eye_catchlight2"] = principled("eye_catchlight", (1, 1, 1), 0.5, tex=EYE_T + "/catchlight_small.png", alpha_tex=True,
                                      emission=2.5)
    M["lid_shadow"] = principled("lid_shadow", (1, 1, 1), 0.9, tex=EYE_T + "/lid_shadow.png", alpha_tex=True, spec=0.0)
    M["liner"] = principled("fixed_liner", (1, 1, 1), 0.55, tex=EYE_T + "/liner.png", alpha_tex=True, spec=0.2)
    M["lash"] = principled("fixed_lash", (1, 1, 1), 0.5, tex=EYE_T + "/lash_cards.png", alpha_tex=True, spec=0.2, blend="HASHED")
    M["lash_lower"] = principled("fixed_lash_lower", (1, 1, 1), 0.6, tex=EYE_T + "/lash_lower.png", alpha_tex=True, spec=0.1)
    M["brow"] = principled("hair_brow", hair, 0.7, tex=FACE_T + "/brow.png", alpha_tex=True, spec=0.15)
    M["facepaint"] = principled("facepaint", (1, 1, 1), 0.5, tex=FACE_T + "/facepaint.png", alpha_tex=True, spec=0.45)
    M["lips"] = principled("lips", (1, 1, 1), 0.3, tex=FACE_T + "/lips.png", alpha_tex=True, spec=0.6,
                           rough_tex=FACE_T + "/lips_rough.png", coat=0.35)
    return M
