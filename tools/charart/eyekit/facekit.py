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
    R=0.0330,          # eyeball radius (m): a large, flat-ish ball behind the opening (stylised)
    half_ipd=0.048,    # eyeball centre |x| (m) -> inner-corner gap ~1.05 E
    raise_=0.004,      # eye region moved up (m) -> eye line ~0.53 H
    iris=32.0,         # iris angular radius (deg)
    A_in=45.0, A_out=46.0,   # opening half-widths (deg) towards the nose / the temple
    b_in=0.0, b_out=5.0,     # corner heights (deg): outer corner lifted = +3..4 deg tilt
    Hu=15.5, Hl=29.5,        # upper / lower lid heights above/below the corner line (deg): lid covers ~12 % of the iris, lower lid touches it
    pu=0.86, pl=1.08,        # peak position shaping (upper peak slightly inward, lower slightly outward)
    th_u=0.085, th_l=0.050,  # lid margin thickness as a fraction of R (upper ~2.5 mm, lower ~1.5 mm)
    crease=8.5, under=2.5, corner=4.0,   # skin rim offsets beyond the lid margins (deg)
    rim_u=1.095, rim_l=1.042,            # skin rim radius (x R): upper crease depth / flush lower lid
)
# round 3+: the head is rebuilt from the clean MakeHuman head (cleanhead.py); these shape it (FACE_BRIEF 2.1/2.2)
FACE = dict(WH=0.69, face_w=1.05, chin_fwd=0.0035,     # face width / head height target -> lower-face compress; cheek-level widening
            jaw_fill=0.0, chin_fill=0.0, cheeks=0.004, chin_taper=0.20, neck=0.90, toe_in=2.0, ear=0.80,
            nose_proj=0.93, nose_w=0.78, nose_turn=11.0, nose_tip_r=0.0050, nose_smooth=0.35, occiput=0.92, nose_up=0.0,
            muzzle_back=0.0040, lip_keep=0.75, upper_v=1.08, lower_v=1.1, upper_back=0.0030, lower_back=0.0015, corners=0.0016, smile_curve=0.0034, mouth_w=1.22,
            lip_up=5.0, lip_lo=6.2)      # vermilion border in edge rings from the mouth line (upper / lower)
_EYE0, _FACE0 = dict(EYE), dict(FACE)
# per-build presets (deltas on the defaults above); child = FACE_BRIEF 2.1 child column
PRESETS = {
    "soft": dict(eye={}, face={}),
    "slim": dict(eye={}, face={}),
    "sturdy": dict(eye=dict(iris=27.0, Hu=16.5, Hl=24.5, b_out=1.5, A_in=40.5, A_out=41.5, half_ipd=0.0460),
                   face=dict(WH=0.72, nose_proj=0.9, nose_w=0.92, upper_v=1.0, lip_keep=0.65, chin_taper=0.04, mouth_w=1.15)),
    "elder": dict(eye=dict(iris=26.5, Hu=15.5, Hl=24.0, b_out=0.0, A_in=40.0, A_out=41.0, half_ipd=0.0455),
                  face=dict(WH=0.71, nose_proj=0.9, nose_w=0.92, upper_v=1.0, lip_keep=0.6, chin_taper=0.10, mouth_w=1.15)),
    # child (~8-10): FACE_BRIEF 2.1 child column. Same eye kit, rounder/rounder-set face from the MakeHuman child head,
    # eyes lower on a taller forehead, short soft button nose, small round chin, small mouth.
    "child": dict(eye=dict(iris=32.5, Hu=18.5, Hl=31.0, b_out=2.0, A_in=48.5, A_out=49.5, half_ipd=0.0530, raise_=0.003),
                  face=dict(WH=0.785, face_w=1.085, cheeks=0.007, neck_taper=0.12, compress_min=0.84, teeth_back=0.004, teeth_up=0.0052, chin_taper=0.10, chin_fwd=0.0, occiput=0.92, neck=1.0, keep_neck=1.0, skull_clamp=1.0,
                            nose_proj=0.70, nose_w=0.82, nose_turn=15.0, nose_tip_r=0.0055, nose_smooth=0.5,
                            mouth_w=1.28, upper_v=1.0, lower_v=1.05, lip_keep=0.70, corners=0.0012, smile_curve=0.0026,
                            lip_up=4.4, lip_lo=5.6),
                  brow=dict(z_in=0.92, z_peak=1.12, z_tail=0.97, peak_t=0.58, w_in=0.40, w_tail=0.10)),
    # SPEC v25 masculine faces (Face Artist, AD round 77; FACE_BRIEF 2.1 male column): MakeHuman male source head (cleanhead
    # FACE_SOURCES), narrower lidded eyes (no wing, short lashes, no lower lashes), lower flatter thicker brows, wider nose,
    # wider mouth with thinner flush lips, squarer jaw and stronger chin, slightly fuller neck. Same keys / slots / bones.
    "masc": dict(eye=dict(iris=29.0, Hu=11.8, Hl=24.2, b_in=0.0, b_out=1.0, A_in=42.0, A_out=43.0, half_ipd=0.0470),
                 face=dict(WH=0.70, face_w=1.05, cheeks=0.0020, chin_taper=0.0, chin_fwd=0.0075, jaw_fill=0.0040, chin_fill=0.0055,
                           jaw_corner=0.0065, chin_flat=0.0028, jaw_line=0.0035, brow_ridge=0.0030, adams_apple=0.0024, neck=1.03, ear=0.86, orbit_iron=0.85, lid_tuck=1.0, skull_clamp=1.0,
                           nose_proj=1.0, nose_w=1.03, nose_turn=3.0, nose_tip_r=0.0064, nose_smooth=0.40, nose_up=-0.0030,
                           mouth_w=1.30, lip_keep=0.62, upper_v=0.92, lower_v=1.0, upper_back=0.0034, lower_back=0.0020,
                           corners=0.0012, smile_curve=0.0026, muzzle_back=0.0032, lip_up=4.3, lip_lo=5.4,
                           lash_len=0.60, lash_out=0.40, liner_wing=0.0, liner_w=0.70, lower_lash=0.25, tex="_m"),
                 brow=dict(x0=-0.80, x1=1.18, z_in=0.79, z_peak=0.96, z_tail=0.82, peak_t=0.60, w_in=0.64, w_tail=0.26)),
    # elder masculine: the same, plus soft age cues (heavier upper lid, cheeks a little lower and softer, brow tail drooping and
    # bushier, a touch longer nose); smile lines are painted by the facestyle layer (age_lines), never modelled as creases
    "masc_elder": dict(eye=dict(iris=28.0, Hu=10.6, Hl=23.0, b_in=0.0, b_out=-2.0, pu=0.80, A_in=41.0, A_out=42.0, half_ipd=0.0460),
                       face=dict(WH=0.70, face_w=1.05, cheeks=0.0030, cheek_drop=0.008, chin_taper=0.03, chin_fwd=0.0035,
                                 jaw_fill=0.0030, chin_fill=0.0035, jaw_corner=0.0030, chin_flat=0.0010, jaw_line=0.0010, brow_ridge=0.0018, adams_apple=0.0015, neck=1.02, ear=0.92, orbit_iron=0.85, lid_tuck=1.0, skull_clamp=1.0,
                                 nose_proj=1.0, nose_w=1.03, nose_turn=2.0, nose_tip_r=0.0064, nose_smooth=0.40, nose_up=-0.0035,
                                 mouth_w=1.34, lip_keep=0.50, upper_v=0.80, lower_v=0.92, upper_back=0.0036, lower_back=0.0022,
                                 corners=0.0013, smile_curve=0.0030, muzzle_back=0.0030, lip_up=4.0, lip_lo=5.1,
                                 lash_len=0.38, lash_out=0.30, liner_wing=0.0, liner_w=0.65, lower_lash=0.2, tex="_m"),
                       brow=dict(x0=-0.80, x1=1.20, z_in=0.79, z_peak=0.95, z_tail=0.76, peak_t=0.50, w_in=0.76, w_tail=0.34)),
}


def apply_preset(build):
    EYE.clear(); EYE.update(_EYE0); EYE.update(PRESETS.get(build, {}).get("eye", {}))
    FACE.clear(); FACE.update(_FACE0); FACE.update(PRESETS.get(build, {}).get("face", {}))
    BROW.clear(); BROW.update(_BROW0); BROW.update(PRESETS.get(build, {}).get("brow", {}))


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
    _free_name(name, "mesh")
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
    eyes, eyes_old = {}, {}
    for side, c, rr in ex["eyes"]:
        front_y = c[1] - rr[1]
        C = np.array([c[0], front_y + EYE["R"], c[2]])
        eyes_old[side] = C.copy()
        C[0] = np.sign(c[0]) * EYE["half_ipd"]
        C[2] += EYE["raise_"]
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
    return dict(eyes=eyes, eyes_old=eyes_old, mouth=mouth, head=head, jaw=jaw)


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
    d = (co - c0) * (f["cranium"] * w)[:, None] * np.array([1.5, 1.0, 0.0])     # wider + deeper more than taller (rounder)
    fw = sstep(eyez + 0.03, eyez + 0.07, co[:, 2]) * (1 - sstep(eyez + 0.10, eyez + 0.16, co[:, 2])) * sstep(-0.10, -0.15, co[:, 1])
    d[:, 1] -= f["forehead"] * fw
    top = sstep(eyez + 0.08, eyez + 0.17, co[:, 2])
    d[:, 0] += co[:, 0] * 0.06 * top
    out["hv_cranium"] = d
    # hv_jaw: softer, narrower jaw + small chin (shorter lower face, chin a touch forward)
    d = np.zeros_like(co)
    lowf = sstep(mo[2] + 0.025, mo[2] - 0.02, co[:, 2]) * sstep(mo[2] - 0.11, mo[2] - 0.06, co[:, 2]) * (co[:, 1] < hc[1] + 0.03)
    # cheek/jaw FILL (FACE_BRIEF 2.2): +7 mm per side at the mouth line fading to +3 mm at the chin, 0 above the cheekbones
    # chin taper: the jaw narrows gently below the mouth line to a rounded chin (never a point)
    tz = sstep(mo[2] + 0.004, mo[2] - 0.034, co[:, 2]) * sstep(mo[2] - 0.085, mo[2] - 0.05, co[:, 2])
    fh = sstep(hc[1] + 0.03, hc[1] - 0.03, co[:, 1])
    d[:, 0] -= co[:, 0] * f["chin_taper"] * tz * fh
    cw = np.exp(-((co[:, 0] / 0.03) ** 2 + ((co[:, 2] - (mo[2] - 0.036)) / 0.02) ** 2)) * sstep(hc[1] - 0.05, hc[1] - 0.09, co[:, 1])
    d[:, 1] -= f["chin_fwd"] * cw
    side = sstep(0.012, 0.045, np.abs(co[:, 0]))
    zprof = np.interp(co[:, 2] - mo[2], [-0.075, -0.05, -0.03, 0.0, 0.025, 0.05], [0.0, f["chin_fill"], 0.008, f["jaw_fill"], 0.006, 0.0])
    front_half = sstep(hc[1] + 0.03, hc[1] - 0.02, co[:, 1])
    d[:, 0] += np.sign(co[:, 0]) * zprof * side * front_half
    d[:, 1] -= 0.35 * zprof * side * front_half * sstep(0.03, 0.06, np.abs(co[:, 0]))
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
    regb = np.exp(-(((co[:, 0]) / 0.04) ** 2 + ((co[:, 2] - mo[2] + 0.004) / 0.028) ** 2) ** 1.5) * (co[:, 1] < mo[1] + 0.035)
    d[:, 1] += f["mouth_back"] * regb
    lipw = np.exp(-(((co[:, 0]) / 0.026) ** 2 + ((co[:, 2] - mo[2]) / 0.012) ** 2) ** 2) * (co[:, 1] < mo[1] + 0.02)
    dz = co[:, 2] - mo[2]
    d[:, 2] += dz * (np.where(dz > 0, f["upper_v"], f["lips_v"]) - 1) * lipw
    lowl = lipw * sstep(0.0005, -0.004, dz)
    d[:, 1] += f["lower_back"] * lowl
    d[:, 2] += f["mouth_up"] * reg
    d[:, 1] -= f["lips_fwd"] * lipw
    bow = sum(np.exp(-(((co[:, 0] - s * 0.0058) / 0.004) ** 2 + ((co[:, 2] - mo[2] - 0.007) / 0.004) ** 2)) for s in (1, -1))
    d[:, 1] -= 0.0007 * bow
    for sx in (1, -1):
        cp = np.array([sx * 0.027, mo[1] + 0.006, mo[2]])          # pre-widening corner (x 1.3 -> ~35 mm)
        wc = np.exp(-np.sum(((co - cp) / np.array([0.010, 0.012, 0.008])) ** 2, axis=1))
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


def nose_smooth_delta(co, faces, L, iters=60):
    """part of hv_jaw: softens the base head's alar creases / nose-to-cheek lines (Taubin, no shrink); tip untouched."""
    mo = L["mouth"]
    w = np.zeros(len(co))
    for sx in (1, -1):
        c = np.array([sx * 0.024, mo[1] + 0.004, mo[2] + 0.03])
        w = np.maximum(w, np.exp(-np.sum(((co - c) / np.array([0.016, 0.03, 0.022])) ** 2, axis=1)))
    w *= (co[:, 1] < L["head"][1] - 0.06)
    P = taubin(co, edges_of(faces), np.clip(w * 1.2, 0, 0.9), iters)
    return P - co


def eye_move_delta(co, L):
    """hv_eyes part 0: carry the skin round each old eye centre to the kit's new centre (closer together, a little higher)."""
    d = np.zeros_like(co)
    for side in ("Left", "Right"):
        old, new = L["eyes_old"][side], L["eyes"][side]
        T = new - old
        dist = np.linalg.norm((co - old) / np.array([1.0, 1.4, 1.0]), axis=1)
        w = sstep(0.07, 0.03, dist) * (co[:, 1] < L["head"][1] - 0.03)
        d += T[None, :] * w[:, None]
    return d


def nose_landmarks(co, L):
    eyez = L["eyes"]["Left"][2]
    mo = L["mouth"]
    m = (np.abs(co[:, 0]) < 0.004) & (co[:, 2] > mo[2] + 0.015) & (co[:, 2] < eyez - 0.015)
    i = np.nonzero(m)[0][np.argmin(co[m, 1])]
    return co[i].copy()


def nose_delta(co, faces, L):
    """hv_nose: alae x0.8, smooth bridge (no planes), rounded tip (sphere blend, ~9 mm ball) upturned ~12 deg, slightly shorter."""
    tip = nose_landmarks(co, L)
    P = co.copy()
    # alae narrower
    al = sstep(0.006, 0.012, np.abs(P[:, 0])) * sstep(0.035, 0.02, np.abs(P[:, 0])) * \
        np.exp(-((P[:, 2] - (tip[2] - 0.006)) / 0.012) ** 2) * (P[:, 1] < tip[1] + 0.035)
    P[:, 0] *= 1 - 0.2 * al
    # rounded tip: pull towards a 4.5 mm sphere just behind the tip
    c = tip + np.array([0, 0.0045, 0.0005])
    q = P - c
    dist = np.linalg.norm(q, axis=1)
    w = sstep(0.011, 0.004, dist) * (P[:, 1] < c[1])
    sph = c + q / np.maximum(dist, 1e-9)[:, None] * 0.0045
    P = P + (sph - P) * (0.55 * w)[:, None]
    # upturn: rotate the tip region about a pivot at the nose base
    piv = tip + np.array([0, 0.014, -0.004])
    a = math.radians(12)
    wt = sstep(0.016, 0.004, np.linalg.norm(P - tip, axis=1)) * (P[:, 1] < piv[1])
    q = P - piv
    y = q[:, 1] * math.cos(a) + q[:, 2] * math.sin(a)
    z = -q[:, 1] * math.sin(a) + q[:, 2] * math.cos(a)
    rot = np.stack([q[:, 0], y, z], 1) + piv
    P = P + (rot - P) * wt[:, None]
    # smooth the bridge / side planes
    eyez = L["eyes"]["Left"][2]
    wb = sstep(0.022, 0.008, np.abs(P[:, 0])) * sstep(tip[2] + 0.004, tip[2] + 0.014, P[:, 2]) * \
        sstep(eyez + 0.02, eyez + 0.0, P[:, 2]) * (P[:, 1] < L["head"][1] - 0.08)
    P = taubin(P, edges_of(faces), np.clip(wb, 0, 0.9), 40)
    return P - co


def face_smooth_delta(co, faces, L, frames, iters=50):
    """Curvature pass (FACE_BRIEF 3.4-3.5): mask-protected Taubin over cheeks, forehead, jaw, temples and neck front."""
    mo = L["mouth"]
    tip = nose_landmarks(co, L)
    w = (co[:, 1] < L["head"][1] + 0.02).astype(float)
    w *= sstep(0.012, 0.022, np.linalg.norm((co - mo) / np.array([1.0, 1.0, 1.6]), axis=1))   # protect lips
    w *= sstep(0.010, 0.018, np.linalg.norm(co - tip, axis=1))                                 # protect nose tip
    for F in frames:
        w *= sstep(1.35, 1.75, np.linalg.norm(co - F.C, axis=1) / F.R)                          # protect eyes/lids
    P = taubin(co, edges_of(faces), np.clip(w * 0.7, 0, 0.9), iters)
    return P - co


def socket_delta(co, frames, nsec=36, helper=None, faces=None):
    """hv_eyes: remaps the head's eye opening onto the kit's skin rim. Skin round each eye is re-spread in angle (the old
    lid margin lands exactly on the kit rim, everything out to ~14 deg beyond blends back to the original), the rim is
    set to rim_u/rim_l x R (soft upper crease, flush lower lid) and the socket interior tucks behind the eyeball.
    helper = {side: (centre, radius)} of the natural (MakeHuman) eyeball: verts inside it are the socket interior and
    the first ring outside is the lid margin."""
    d = np.zeros_like(co)
    nbr = None
    if faces is not None:
        E = edges_of(faces)
        nbr = [[] for _ in range(len(co))]
        for a_, b_ in E:
            nbr[a_].append(b_)
            nbr[b_].append(a_)
    for F in frames:
        p = F.p
        a, b, r, yf = F.ab(co)
        ac = (p["A_out"] - p["A_in"]) / 2
        bc = (p["b_in"] + p["b_out"]) / 2
        rho = np.hypot(a - ac, b - bc)
        psi = np.arctan2(b - bc, a - ac)
        near = (r < 1.9) & (yf > 0.05) & (rho < 80)
        sec = ((psi + np.pi) / (2 * np.pi) * nsec).astype(int) % nsec
        rho0 = np.full(nsec, np.nan)
        if helper is not None:
            hc_, hr_ = helper[F.side]
            cup = (np.linalg.norm((co - hc_) / hr_, axis=1) < 1.035) & near
            margin = np.zeros(len(co), bool)
            for i in np.nonzero(near & ~cup)[0]:
                if any(cup[j] for j in nbr[i]):
                    margin[i] = True
            for k in range(nsec):
                m = margin & (sec == k)
                if m.any():
                    rho0[k] = np.median(rho[m])
        else:
            cup = r < 0.985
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
        fpos = (psi + np.pi) / (2 * np.pi) * nsec - 0.5
        R0 = np.interp(fpos, idx, rho0, period=nsec)
        R1 = np.interp(fpos, idx, rho1, period=nsec)
        Rout = np.maximum(R0, R1) + 16
        new_rho = np.where(rho < R0, rho * R1 / np.maximum(R0, 1e-3), R1 + (rho - R0) * (Rout - R1) / np.maximum(Rout - R0, 1e-3))
        new_rho = np.where(rho < Rout, new_rho, rho)
        if helper is not None:
            new_rho = np.where(cup, np.minimum(new_rho, R1 - 1.0), np.maximum(new_rho, np.where(rho < Rout, R1, 0)))
        upper = np.sin(psi) > 0
        rim_r = np.where(upper, p["rim_u"], p["rim_l"])
        # radial target: at the rim = rim_r, blending back to the original radius ~14 deg outside; inside = tucked
        k = sstep(0, 14, new_rho - R1)
        tgt = rim_r + (np.maximum(r, rim_r + 0.015) - rim_r) * k
        tgt = np.where(cup, np.minimum(r, 0.90), tgt)
        fade = sstep(Rout - 8, Rout, rho)
        tgt = np.where(cup, tgt, tgt * (1 - fade) + r * fade)
        sel = near & ((rho < Rout) | cup)
        na = ac + new_rho * np.cos(psi)
        nb = bc + new_rho * np.sin(psi)
        newp = F.pt(na[sel], nb[sel], tgt[sel])
        d[sel] += newp - co[sel]
    return d


def nostril_fill(co, faces, L, iters=80):
    """Nostrils become soft dimples: verts not visible from the front-below are relaxed onto a membrane (rim pinned)."""
    tip = nose_landmarks(co, L)
    box = np.nonzero((np.abs(co[:, 0]) < 0.024) & (np.abs(co[:, 2] - (tip[2] - 0.006)) < 0.016) & (co[:, 1] < tip[1] + 0.04))[0]
    bvh = BVHTree.FromPolygons([tuple(v) for v in co], faces)
    hid = np.zeros(len(co), bool)
    dirs = [Vector((0, -1, -0.9)).normalized(), Vector((0, -1, -0.25)).normalized(), Vector((0.5, -1, -0.8)).normalized(), Vector((-0.5, -1, -0.8)).normalized()]
    for i in box:
        o = Vector(co[i])
        hid[i] = all(bvh.ray_cast(o + dd * 0.0004, dd, 0.2)[0] is not None for dd in dirs)
    P = relax(co, edges_of(faces), hid, iters)
    return P - co, hid


def edges_of(faces):
    e = []
    for f in faces:
        for i in range(len(f)):
            e.append((f[i], f[(i + 1) % len(f)]))
    e = np.array(e)
    e = np.unique(np.sort(e, axis=1), axis=0)
    return e


def taubin(P, edges, w, iters=30, lam=0.5, mu=-0.53):
    """Taubin (non-shrinking) smoothing, per-vertex strength w in [0, 1]."""
    P = P.copy()
    n = len(P)
    deg = np.zeros(n)
    np.add.at(deg, edges[:, 0], 1)
    np.add.at(deg, edges[:, 1], 1)
    deg = np.maximum(deg, 1)
    for it in range(iters * 2):
        f = lam if it % 2 == 0 else mu
        acc = np.zeros_like(P)
        np.add.at(acc, edges[:, 0], P[edges[:, 1]])
        np.add.at(acc, edges[:, 1], P[edges[:, 0]])
        L = acc / deg[:, None] - P
        P = P + (f * w)[:, None] * L
    return P


def orbit_smooth_delta(co, faces, frames, inner=3.0, outer=62.0, iters=90):
    """hv_eyes (part 2): irons out the old oversized orbit ring (puffy rim + tear-trough creases) around the kit's rim."""
    w = np.zeros(len(co))
    for F in frames:
        p = F.p
        a, b, r, yf = F.ab(co)
        ac = (p["A_out"] - p["A_in"]) / 2
        bc = (p["b_in"] + p["b_out"]) / 2
        rho = np.hypot(a - ac, b - bc)
        psi = np.arctan2(b - bc, a - ac)
        R1 = np.interp(psi, np.linspace(-np.pi, np.pi, 73), rim_radius(F, np.linspace(-np.pi, np.pi, 73), ac, bc))
        x = rho - R1
        wi = sstep(inner, inner + 6, x) * (1 - sstep(outer - 20, outer, x)) * (yf > -0.1) * (r < 3.2) * (r > 0.99)
        w = np.maximum(w, wi)
    P = taubin(co, edges_of(faces), w * 0.9, iters)
    return P - co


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
    for k, (dx, dz, size) in enumerate(((-0.40, 0.36, 0.37), (0.40, -0.38, 0.13))):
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
    # skirt: 3 more rows beyond the rim that follow the skin from underneath (closes any pocket the head leaves)
    for j in range(1, 4):
        rows.append((brim + sgn * 3.0 * j, np.full_like(ts, rimr - 0.02)))
    bvh = getattr(F, "bvh", None)
    if bvh is not None:
        nrow = len(rows)
        tuck_ok = lambda dh, r: dh < r + 0.6      # a far hit is another part of the head (brow / cheek), not this skin
        tuck = FACE.get("lid_tuck", 0.0)     # masculine (Face Artist): no rim row may stand outside the (flatter) male orbit skin
        for k in range(nrow - 7, nrow):
            b, r = rows[k]
            w = min(1.0, (k - (nrow - 7) + 1) / 4.0)
            dirs = F.dir(a, b)
            rn = r.copy()
            for i in range(len(ts)):
                o = Vector(F.C + dirs[i] * F.R * 0.75)
                hit = bvh.ray_cast(o, Vector(dirs[i]), F.R * (2.2 if tuck else 1.4))
                if hit[0] is not None:
                    dh = 0.75 + hit[3] / F.R
                    if tuck and not tuck_ok(dh, r[i]):
                        continue
                    if dh - 0.03 > r[i] or k >= nrow - 5:
                        rn[i] = r[i] + (dh - 0.03 - r[i]) * w
                    if tuck and rn[i] > dh - 0.045:
                        rn[i] = dh - 0.045
            rows[k] = (b, rn)
    V = np.concatenate([F.pt(a, b, r) for b, r in rows])
    U = np.concatenate([np.stack([ts, np.full_like(ts, k / (len(rows) - 1))], 1) for k in range(len(rows))])
    return V, U, len(ts), len(rows)


def lid_colors(F, V, which, nu, nr):
    """Vertex colour (COLOR_0 'Col'): warm rose lid tint near the margin, darker inside the crease, soft corner shading."""
    col = np.ones((len(V), 3))
    vv = np.repeat(np.arange(nr), nu) / (nr - 1)
    tt = np.tile(np.linspace(-0.45, 1.2, nu), nr)
    if which == "upper":
        tint = np.array([0.84, 0.62, 0.66])
        w = (1 - sstep(0.15, 0.9, vv)) * 0.55 + 0.35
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


def lid_keys(F):
    """Expression keys of every lid-riding mesh: name -> (upper margin fn, lower margin fn, lashes folded down?).
    wink / smirk act on the character's LEFT eye only (zero-delta keys on the right)."""
    up, lo, su, sl = F.upper, F.lower, F.su, F.sl
    left = F.side == "Left"
    blink = (lambda t: lo(t) + 0.8 * sl(t) - 0.3, lambda t: lo(t) + 1.5 * sl(t), True)
    rest = (up, lo, False)
    return {
        "blink": blink,
        "smile": (lambda t: up(t) - 2.5 * su(t), lambda t: lo(t) + 5.0 * sl(t), False),
        "soft_smile": (lambda t: up(t) - 1.2 * su(t), lambda t: lo(t) + 2.5 * sl(t), False),
        "surprised": (lambda t: up(t) + 6.0 * su(t), lambda t: lo(t) - 1.5 * sl(t), False),
        "sad": (lambda t: up(t) - 3.5 * su(t) - 3.5 * np.asarray(t), lambda t: lo(t) + 0.5 * sl(t), False),
        "look_u": (lambda t: up(t) + 5.0 * su(t), lambda t: lo(t) + 2.0 * sl(t), False),
        "look_d": (lambda t: up(t) - 7.0 * su(t), lambda t: lo(t) - 3.0 * sl(t), False),
        "wink": blink if left else rest,
        "smirk": (lambda t: up(t) - 1.0 * su(t), lambda t: lo(t) + 3.0 * sl(t), False) if left else rest,
    }


def build_lids(F, skin_mat):
    out = []
    for which in ("upper", "lower"):
        mfn = F.upper if which == "upper" else F.lower
        V, U, nu, nr = lid_shell(F, which, mfn)
        faces = grid_faces(nu, nr, flip=(which == "upper") ^ (F.sx < 0))
        o = mesh_obj(("LidUpper" if which == "upper" else "LidLower") + F.side, V, faces, U, [skin_mat])
        set_col(o, lid_colors(F, V, which, nu, nr))
        for kname, (fu, fl, _) in lid_keys(F).items():
            add_key(o, kname, lid_shell(F, which, fu if which == "upper" else fl)[0])
        out.append(o)
    return out


def liner_geo(F, mfn):
    """Bold upper liner on the lid's outer surface: thin at the inner corner, thick at the outer corner, then an outward
    flick (wing) rising past the corner. U along the lid, V across."""
    p = F.p
    n = 44
    ts = np.linspace(0.06, 1.0, n)
    a = F.a_of_t(ts)
    bm_ = mfn(ts)
    th = p["th_u"] * (0.35 + 0.65 * F.su(ts))
    lw_ = FACE.get("liner_w", 1.0)
    w = (5.5 + 12.5 * ((ts - 0.06) / 0.94) ** 1.1) * lw_                           # width in degrees up the lid (bold)
    r0 = 1.0 + th + 0.006
    lo0 = F.pt(a, bm_ - 1.05, 1.0 + th * 0.5 + 0.004)        # wraps over the rolled lid margin
    lo = F.pt(a, bm_ + 0.1, r0)
    hi = F.pt(a, bm_ + w, r0 + 0.004)
    # wing: from the outer corner outwards and up, tapering to a point
    m = 9
    k = np.linspace(0, 1, m + 1)[1:]
    a_end = F.a_of_t(1.0)
    b_end = mfn(np.array([1.0]))[0]
    wg = FACE.get("liner_wing", 1.0)                 # masculine: 0 = no wing (the strip just ends at the outer corner)
    wa = a_end + k * 14.0 * max(wg, 0.08)
    wb = b_end + (k * 6.5 + k ** 2 * 3.0) * wg
    ww = ((5.5 + 12.5) * lw_ * (1 - k) ** 0.9 + 0.2) * (1.0 if wg > 0 else (1 - k) ** 2)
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
    for kname, (fu, fl, _) in lid_keys(F).items():
        add_key(o, kname, liner_geo(F, fu)[0])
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
        length = F.R * (0.19 + 0.17 * tm) * L * FACE.get("lash_len", 1.0)
        upv = F.up if not blink else -F.up * 0.6 + F.fwd * 0.4
        outward = F.out * (0.15 + 0.85 * tm ** 1.5)[:, None] * FACE.get("lash_out", 1.0)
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
    for kname, (fu, fl, down) in lid_keys(F).items():
        add_key(o, kname, lash_geo(F, fu, blink=down)[0])
    return o


def lower_lash_geo(F, mfn):
    p = F.p
    n = 24
    ts = np.linspace(0.40, 0.99, n)
    a = F.a_of_t(ts)
    bm_ = mfn(ts)
    th = p["th_l"] * (0.35 + 0.65 * F.sl(ts))
    w = (1.2 + 1.6 * ts) * FACE.get("lower_lash", 1.0)
    top = F.pt(a, bm_ + 0.1, 1.0 + th + 0.003)
    bot = F.pt(a + 0.8 * ts, bm_ - w, 1.0 + th * 0.6 + 0.03)
    V = np.vstack([top, bot])
    uu = np.linspace(0, 1, n)
    U = np.vstack([np.stack([uu, np.zeros(n)], 1), np.stack([uu, np.ones(n)], 1)])
    return V, U, n


def build_lower_lash(F, mat):
    V, U, n = lower_lash_geo(F, F.lower)
    o = mesh_obj("LashLower" + F.side, V, grid_faces(n, 2, flip=(F.sx < 0)), U, [mat])
    for kname, (fu, fl, _) in lid_keys(F).items():
        add_key(o, kname, lower_lash_geo(F, fl)[0])
    return o


def shadow_geo(F, mfn):
    n = 30
    ts = np.linspace(0.08, 0.97, n)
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
    for kname, (fu, fl, _) in lid_keys(F).items():
        add_key(o, kname, shadow_geo(F, fu)[0])
    return o


# ------------------------------------------------------------------------------------------------ brows
BROW = dict(x0=-0.74, x1=1.16, z_in=0.87, z_peak=1.12, z_tail=0.93, peak_t=0.64, w_in=0.56, w_tail=0.17)
_BROW0 = dict(BROW)


def brow_curve(F, bvh, raise_=0.0, furrow=0.0, bp=BROW):
    R = F.R
    n = 36
    t = np.linspace(0, 1, n)
    x = F.C[0] + F.sx * R * (bp["x0"] + (bp["x1"] - bp["x0"]) * t)
    arch = np.where(t < bp["peak_t"], np.clip(np.sin(0.5 * np.pi * np.clip(t / bp["peak_t"], 0, 1)), 0, 1) ** 1.1,
                    np.clip(np.cos(0.5 * np.pi * np.clip(t - bp["peak_t"], 0, 1) / (1 - bp["peak_t"])), 0, 1) ** 1.3)
    zc = bp["z_in"] + (bp["z_tail"] - bp["z_in"]) * t
    z = F.C[2] + R * (zc + (bp["z_peak"] - (bp["z_in"] + bp["z_tail"]) / 2) * arch * 1.25)
    z += R * raise_ * (0.30 + 0.25 * arch + 0.15 * (1 - t))
    z -= R * furrow * 0.22 * (1 - t) ** 1.5
    z += R * furrow * 0.05 * t
    x -= F.sx * R * furrow * 0.10 * (1 - t) ** 2
    hw = R * (bp["w_in"] * (1 - t) ** 0.7 + bp["w_tail"] * t) * 0.5 + R * 0.05
    V, U = [], []
    for side in (-1, 0, 1):
        for i in range(n):
            pt0 = Vector((x[i], F.C[1] - 0.2, z[i] + side * hw[i]))
            hit = bvh.ray_cast(pt0, Vector((0, 1, 0)))
            pos = np.array(hit[0]) if hit[0] else np.array([x[i], F.C[1] - 0.03, z[i] + side * hw[i]])
            nrm = np.array(hit[1]) if hit[1] else np.array([0, -1, 0])
            V.append(pos + nrm * 0.0012 + np.array([0, -0.0016, 0]))
            U.append((t[i], 0.5 + 0.5 * side))
    return np.array(V), np.array(U), n


def build_brows(frames, bvh, mat):
    obs = []
    for F in frames:
        V, U, n = brow_curve(F, bvh)
        o = mesh_obj("Brow" + F.side, V, grid_faces(n, 3, flip=(F.sx > 0)), U, [mat])
        add_key(o, "raise", brow_curve(F, bvh, raise_=1.0)[0])
        add_key(o, "furrow", brow_curve(F, bvh, furrow=1.0)[0])
        add_key(o, "smile", brow_curve(F, bvh, raise_=0.25)[0])
        add_key(o, "soft_smile", brow_curve(F, bvh, raise_=0.12)[0])
        add_key(o, "surprised", brow_curve(F, bvh, raise_=1.1)[0])
        add_key(o, "sad", brow_curve(F, bvh, furrow=-1.7)[0])
        add_key(o, "wink", brow_curve(F, bvh, raise_=-0.25 if F.side == "Left" else 0.1)[0])
        add_key(o, "smirk", brow_curve(F, bvh, raise_=0.85 if F.side == "Left" else -0.1)[0])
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
            cp = np.array([sx * 0.035, mo[1] + 0.008, mo[2] + 0.002])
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
LIPS_FRAME = dict(half=0.045)


def overlay_from(body, co_def, keys, name, face_pred, uv_fn, offset, mat, face_idx=None, uv_idx=None):
    """Copy the selected faces of the head (with every shape key) as a thin overlay shell pushed `offset` m out."""
    if face_idx is not None:
        polys = [p for p in body.data.polygons if p.index in face_idx]
    else:
        polys = [p for p in body.data.polygons if face_pred(np.array(p.center), np.array(p.normal))]
    used = sorted({v for p in polys for v in p.vertices})
    rm = {u: i for i, u in enumerate(used)}
    faces_all = [tuple(p.vertices) for p in body.data.polygons]
    nrm = vnormals_of(co_def, faces_all)
    V = co_def[used] + nrm[used] * offset
    F_ = [[rm[v] for v in p.vertices] for p in polys]
    uv = uv_idx(used) if uv_idx is not None else uv_fn(co_def[used])
    o = mesh_obj(name, V, F_, uv, [mat])
    for kname, dk in keys.items():
        add_key(o, kname, V + dk[used])
    o["src_verts"] = used
    return o, used


def cheek_delta(co, L, f=None):
    """Soft cheek apples + optional cheek/jaw fill so the front contour is one convex curve down to a rounded chin."""
    f = f or FACE
    eyez = L["eyes"]["Left"][2]
    mo = L["mouth"]
    hc = L["head"]
    d = np.zeros_like(co)
    for sx in (1, -1):
        ck = np.array([sx * 0.058, L["eyes"]["Left"][1] - 0.018, eyez - 0.036 - f.get("cheek_drop", 0.0)])
        wc = np.exp(-np.sum(((co - ck) / np.array([0.026, 0.03, 0.018])) ** 2, axis=1))
        n = co - np.array([0, hc[1], eyez - 0.03])
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        d += n * (f["cheeks"] * wc)[:, None]
    # chin taper: the jaw narrows gently below the mouth line to a rounded chin (never a point)
    tz = sstep(mo[2] + 0.004, mo[2] - 0.034, co[:, 2]) * sstep(mo[2] - 0.085, mo[2] - 0.05, co[:, 2])
    fh = sstep(hc[1] + 0.03, hc[1] - 0.03, co[:, 1])
    d[:, 0] -= co[:, 0] * f["chin_taper"] * tz * fh
    cw = np.exp(-((co[:, 0] / 0.03) ** 2 + ((co[:, 2] - (mo[2] - 0.036)) / 0.02) ** 2)) * sstep(hc[1] - 0.05, hc[1] - 0.09, co[:, 1])
    d[:, 1] -= f["chin_fwd"] * cw
    side = sstep(0.012, 0.045, np.abs(co[:, 0]))
    zprof = np.interp(co[:, 2] - mo[2], [-0.075, -0.05, -0.03, 0.0, 0.025, 0.05], [0.0, f["chin_fill"], (f["chin_fill"] + f["jaw_fill"]) / 2, f["jaw_fill"], f["jaw_fill"] * 0.55, 0.0])
    front_half = sstep(hc[1] + 0.03, hc[1] - 0.02, co[:, 1])
    d[:, 0] += np.sign(co[:, 0]) * zprof * side * front_half
    if f.get("jaw_corner", 0.0) > 0:
        # masculine: a soft jaw corner (gonial angle) below and behind the mouth corners -> rounded-square lower face, no edge
        for sx in (1, -1):
            jc = np.array([sx * 0.062, hc[1] - 0.030, mo[2] - 0.040])
            wj = np.exp(-np.sum(((co - jc) / np.array([0.030, 0.034, 0.022])) ** 2, axis=1))
            d[:, 0] += sx * f["jaw_corner"] * wj * (np.sign(co[:, 0]) == sx)
            d[:, 2] -= 0.35 * f["jaw_corner"] * wj * (np.sign(co[:, 0]) == sx)
    return d


def masc_post_delta(co, L, f=None):
    """Masculine shaping applied AFTER the smoothing passes (Face Artist, AD round 82), so these soft forms survive: forward brow
    mass, Adam's apple, flat square chin front, jaw-to-neck turn."""
    f = f or FACE
    eyez = L["eyes"]["Left"][2]
    mo = L["mouth"]
    hc = L["head"]
    d = np.zeros_like(co)
    if f.get("brow_ridge", 0.0) > 0:
        # masculine: a soft forward brow mass over both eyes (one smooth band, no ridge line); the brow strips ray-cast onto it
        zc = eyez + 0.022
        wbr = np.exp(-((co[:, 0] / 0.052) ** 4 + ((co[:, 2] - zc) / 0.011) ** 2)) * sstep(hc[1] - 0.05, hc[1] - 0.08, co[:, 1])
        d[:, 1] -= f["brow_ridge"] * wbr
    if f.get("adams_apple", 0.0) > 0:
        # masculine: soft Adam's apple on the neck front (above the neck-seam band)
        wa = np.exp(-((co[:, 0] / 0.011) ** 2 + ((co[:, 2] - (mo[2] - 0.066)) / 0.011) ** 2)) * sstep(hc[1] - 0.02, hc[1] - 0.05, co[:, 1])
        d[:, 1] -= f["adams_apple"] * wa
    if f.get("chin_flat", 0.0) > 0:
        # masculine: flatter, squarer chin front (the chin's side columns come forward to the centre's plane)
        cz = mo[2] - 0.040
        wcf = np.exp(-(((np.abs(co[:, 0]) - 0.016) / 0.010) ** 2 + ((co[:, 2] - cz) / 0.016) ** 2)) * sstep(hc[1] - 0.05, hc[1] - 0.09, co[:, 1])
        d[:, 1] -= f["chin_flat"] * wcf
    if f.get("jaw_line", 0.0) > 0:
        # masculine: a defined jaw-to-neck turn - the soft tissue under the jaw line moves up / in, so the jaw edge reads in 3/4
        for sx in (1, -1):
            jl = np.array([sx * 0.045, hc[1] - 0.030, mo[2] - 0.062])
            wl = np.exp(-np.sum(((co - jl) / np.array([0.030, 0.030, 0.010])) ** 2, axis=1)) * (np.sign(co[:, 0]) == sx)
            d[:, 2] += f["jaw_line"] * wl
            d[:, 0] -= sx * 0.6 * f["jaw_line"] * wl
    return d


# ------------------------------------------------------------------------------------------------ materials (Cycles preview + glTF)
def img(path, non_color=False):
    im = bpy.data.images.load(path, check_existing=True)
    if non_color:
        im.colorspace_settings.name = "Non-Color"
    return im


def _free_name(name, kind):
    """Rename any existing datablock called `name` so ours keeps the exact role name (Godot reads material names)."""
    coll = bpy.data.materials if kind == "mat" else bpy.data.meshes
    old = coll.get(name)
    if old is not None:
        old.name = name + "_cached"


def principled(name, base=(1, 1, 1), rough=0.6, tex=None, alpha_tex=False, vcol=False, emission=0.0, spec=0.5,
               sss=0.0, coat=0.0, transmission=0.0, ior=1.45, rough_tex=None, blend="BLEND", alpha=1.0):
    _free_name(name, "mat")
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
    sx = FACE.get("tex", "")        # "_m": masculine textures in textures_m/ (same file names, so image names stay; paint.py --masc : short lashes, no-wing liner, fuller brow, matte lips)
    M["skin"] = principled("skin", skin, 0.62, vcol=True, sss=0.35, spec=0.30)
    M["eye_sclera"] = principled("kit_sclera", (1, 1, 1), 0.15, tex=EYE_T + "/sclera.png", spec=0.3)
    M["eye"] = principled("kit_iris", (1, 1, 1), 0.85, tex=EYE_T + f"/iris_{iris}.png", spec=0.0)      # matte: a glossy concave bowl made the pupil go grey/black with gaze
    M["eye_cornea"] = principled("kit_cornea", (1, 1, 1), 0.03, spec=0.5, alpha=0.06)     # same faint glossy shell as in Godot (a refracting lens made the pupil change with gaze)
    M["eye_catchlight"] = principled("kit_catchlight", (1, 1, 1), 0.5, tex=EYE_T + "/catchlight_big.png", alpha_tex=True,
                                     emission=2.5)
    M["eye_catchlight2"] = principled("kit_catchlight_small", (1, 1, 1), 0.5, tex=EYE_T + "/catchlight_small.png", alpha_tex=True,
                                      emission=2.5)
    M["lid_shadow"] = principled("kit_lidshadow", (1, 1, 1), 0.9, tex=EYE_T + "/lid_shadow.png", alpha_tex=True, spec=0.0)
    M["liner"] = principled("kit_liner", (1, 1, 1), 0.55, tex=EYE_T + sx + "/liner.png", alpha_tex=True, spec=0.2)
    M["lash"] = principled("kit_lash", (1, 1, 1), 0.5, tex=EYE_T + sx + "/lash_cards.png", alpha_tex=True, spec=0.2, blend="HASHED")
    M["lash_lower"] = principled("kit_lash_lower", (1, 1, 1), 0.6, tex=EYE_T + sx + "/lash_lower.png", alpha_tex=True, spec=0.1)
    M["brow"] = principled("kit_brow", hair, 0.7, tex=FACE_T + sx + "/brow.png", alpha_tex=True, spec=0.15)
    M["facepaint"] = principled("kit_facepaint", (1, 1, 1), 0.5, tex=FACE_T + sx + "/facepaint.png", alpha_tex=True, spec=0.45)
    M["teeth"] = principled("kit_teeth", (0.90, 0.87, 0.82), 0.45, vcol=True, spec=0.3)
    M["tongue"] = principled("kit_tongue", (0.62, 0.24, 0.26), 0.5, spec=0.3)
    M["mouth_in"] = principled("kit_mouth", (0.20, 0.045, 0.055), 0.6, spec=0.2)
    M["lips"] = principled("kit_lips", (1, 1, 1), 0.3, tex=FACE_T + sx + "/lips.png", alpha_tex=True, spec=0.6,
                           rough_tex=FACE_T + sx + "/lips_rough.png", coat=0.35)
    return M


def measure(co, L, frames):
    """FACE_BRIEF §6 numbers on the stylised head (front view widths in the face half, y < head pivot)."""
    hy = L["head"][1]
    eyez = L["eyes"]["Left"][2]
    mo = L["mouth"]
    front = co[:, 1] < hy - 0.01
    mid = (np.abs(co[:, 0]) < 0.004)
    crown = co[mid, 2].max()
    chin_m = mid & (co[:, 1] < mo[1] + 0.03) & (co[:, 2] < mo[2])
    chin = co[chin_m, 2].min()
    H = crown - chin

    def width(z, tol=0.002, y_lim=hy - 0.04):
        m = (np.abs(co[:, 2] - z) < tol) & (co[:, 1] < y_lim)
        return 2 * np.abs(co[m, 0]).max() if m.any() else 0
    W = max(width(z) for z in np.linspace(eyez - 0.04, eyez + 0.0, 9))
    F = frames[0]
    E = F.R * (math.sin(F.p["A_in"] * D2R) + math.sin(F.p["A_out"] * D2R))
    gap = 2 * (abs(F.C[0]) - F.R * math.sin(F.p["A_in"] * D2R))
    t = np.linspace(0, 1, 101)
    hgt = F.R * (np.sin(F.upper(t) * D2R) - np.sin(F.lower(t) * D2R)).max()
    tip = nose_landmarks(co, L)
    return dict(H=round(H, 4), W=round(W, 4), W_over_H=round(W / H, 3), eye_line=round((crown - eyez) / H, 3),
                E=round(E, 4), E_over_W=round(E / W, 3), gap_over_E=round(gap / E, 2), h_over_w=round(hgt / E, 2),
                jaw_mouth_over_W=round(width(mo[2]) / W, 3), chin_over_W=round(width(mo[2] - 0.014 - 0.08 * H) / W, 3),
                mouth_line=round((crown - mo[2]) / H, 3), nose_len=round((eyez - (tip[2] - 0.006)) / H, 3),
                nose_tip_vs_lips_mm=round((mo[1] - tip[1]) * 1000, 1))


# ================================================================================================ round 3: clean-head pipeline
def relax(P, edges, free, iters=40, fixed_pull=None):
    """Plain Laplacian relaxation of the `free` verts (everything else pinned): a soap-film membrane."""
    P = P.copy()
    n = len(P)
    deg = np.zeros(n)
    np.add.at(deg, edges[:, 0], 1)
    np.add.at(deg, edges[:, 1], 1)
    deg = np.maximum(deg, 1)
    fr = free.astype(float)[:, None]
    for _ in range(iters):
        acc = np.zeros_like(P)
        np.add.at(acc, edges[:, 0], P[edges[:, 1]])
        np.add.at(acc, edges[:, 1], P[edges[:, 0]])
        P = P + fr * 0.6 * (acc / deg[:, None] - P)
    return P


def front_visible(co, faces, idx):
    bvh = BVHTree.FromPolygons([tuple(v) for v in co], faces)
    vis = np.zeros(len(co), bool)
    for i in idx:
        vis[i] = bvh.ray_cast(Vector(co[i]) + Vector((0, -0.0004, 0)), Vector((0, -1, 0)), 0.25)[0] is None
    return vis


def lip_rings(co, faces, mo, jaw_w, nring=12):
    """Edge-ring distance from the mouth line over the front-visible skin: (ring int array, -1 = none; upper bool;
    half mouth width). MakeHuman's lip loops are concentric, so rings follow the real lip shape."""
    n = len(co)
    box = np.nonzero((np.abs(co[:, 0]) < 0.06) & (np.abs(co[:, 2] - mo[2]) < 0.045) & (co[:, 1] < mo[1] + 0.06))[0]
    vis = front_visible(co, faces, box)
    inbox = np.zeros(n, bool)
    inbox[box] = True
    E = edges_of(faces)
    nb = [[] for _ in range(n)]
    for a, b in E:
        nb[a].append(b)
        nb[b].append(a)
    seed = [i for i in box if vis[i] and abs(co[i, 2] - mo[2]) < 0.012 and abs(co[i, 0]) < 0.05 and any((inbox[j] and not vis[j]) for j in nb[i])]
    ring = -np.ones(n, int)
    ring[seed] = 0
    fr = list(seed)
    r = 0
    while fr and r < nring:
        r += 1
        nx = []
        for i in fr:
            for j in nb[i]:
                if inbox[j] and vis[j] and ring[j] < 0:
                    ring[j] = r
                    nx.append(j)
        fr = nx
    upper = jaw_w < 0.5
    hw = float(np.abs(co[ring == 0, 0]).max())
    return ring, upper, hw, (inbox & ~vis)


def mouth_shape(co, faces, ring, upper, hidden, L, f=FACE):
    """Lips part of the skin surface: (1) muzzle pulled back, (2) lip bulge reduced towards a membrane stretched over the
    mouth (lip_keep), (3) upper lip a little fuller, (4) corners lifted + tucked = resting gentle smile."""
    mo = L["mouth"]
    hw = L["mouth_hw"]
    P = co.copy()
    E = edges_of(faces)
    front = (P[:, 1] < L["head"][1] - 0.03)
    # (0) width
    reg = np.exp(-(((P[:, 0]) / (hw * 1.5)) ** 2 + ((P[:, 2] - mo[2]) / 0.022) ** 2) ** 1.5) * front
    P[:, 0] *= 1 + (f["mouth_w"] - 1) * reg
    hw = hw * f["mouth_w"]
    # (1) muzzle back
    wm = np.exp(-(((P[:, 0]) / (hw * 1.25)) ** 2 + ((P[:, 2] - mo[2] + 0.004) / 0.034) ** 2) ** 1.4) * front
    P[:, 1] += f["muzzle_back"] * wm
    # (2) flatten the lips towards the membrane
    lipv = (ring >= 0) & (ring <= 9)
    Pm = relax(P, E, lipv & (ring >= 1), 60)
    w = (1 - f["lip_keep"]) * sstep(9.5, 6.5, ring.astype(float)) * lipv
    P = P + (Pm - P) * w[:, None]
    # (3) fuller upper lip / lower lip: scale ring heights about the mouth line
    line_z = mo[2]
    dz = P[:, 2] - line_z
    wl = lipv * sstep(10, 6, ring.astype(float)) * np.exp(-(P[:, 0] / (hw * 0.8)) ** 4)
    P[:, 2] += dz * (np.where(upper, f["upper_v"], f["lower_v"]) - 1) * wl
    P[:, 1] += f["upper_back"] * wl * upper * sstep(0.5, 3.0, ring.astype(float))
    P[:, 1] += f["lower_back"] * wl * (~upper) * sstep(0.5, 3.0, ring.astype(float))
    # (4) the whole mouth line curves up to the corners (resting gentle smile), corners tucked in
    tt = np.clip(np.abs(P[:, 0]) / hw, 0, 1.15)
    wr = np.exp(-((P[:, 2] - mo[2]) / 0.024) ** 2) * sstep(1.9, 1.15, np.abs(P[:, 0]) / hw) * (P[:, 1] < mo[1] + 0.045)
    P[:, 2] += f["smile_curve"] * tt ** 2.2 * wr
    for sx in (1, -1):
        cp = np.array([sx * hw, mo[1] + 0.012, mo[2]])
        wc = np.exp(-np.sum(((P - cp) / np.array([0.012, 0.02, 0.010])) ** 2, axis=1))
        P[:, 2] += f["corners"] * wc
        P[:, 1] += 0.0012 * wc
    return P


def nose_delta3(co, faces, L, f=FACE):
    """Small soft button nose: less projection, narrower alae, rounded slightly upturned tip, no bridge planes."""
    eyez = L["eyes"]["Left"][2]
    mo = L["mouth"]
    tip = nose_landmarks(co, L)
    P = co.copy()
    front = P[:, 1] < L["head"][1] - 0.06
    # reference depth: the cheeks beside the nose
    m = (np.abs(np.abs(P[:, 0]) - 0.034) < 0.004) & (np.abs(P[:, 2] - tip[2]) < 0.012) & front
    y_ref = float(np.median(P[m, 1])) if m.any() else tip[1] + 0.02
    wz = sstep(tip[2] - 0.016, tip[2] - 0.004, P[:, 2]) * sstep(eyez + 0.012, eyez - 0.022, P[:, 2])
    wn = np.exp(-(np.abs(P[:, 0]) / 0.027) ** 3) * wz * front
    prj = np.where(P[:, 1] < y_ref, (P[:, 1] - y_ref) * (f["nose_proj"] - 1), 0.0)
    P[:, 1] += prj * wn
    wa = np.exp(-(np.abs(P[:, 0]) / 0.03) ** 4) * np.exp(-((P[:, 2] - (tip[2] - 0.004)) / 0.016) ** 2) * front
    P[:, 0] *= 1 - (1 - f["nose_w"]) * wa
    tip = nose_landmarks(P, L)
    # rounded tip (sphere blend)
    r = f["nose_tip_r"]
    c = tip + np.array([0, r, 0.0005])
    q = P - c
    dist = np.linalg.norm(q, axis=1)
    w = sstep(r * 2.2, r * 0.9, dist) * (P[:, 1] < c[1] + 0.002)
    sph = c + q / np.maximum(dist, 1e-9)[:, None] * r
    P = P + (sph - P) * (0.5 * w)[:, None]
    # upturn about the nose base
    piv = tip + np.array([0, 0.014, -0.005])
    a = math.radians(f["nose_turn"])
    wt = sstep(0.02, 0.006, np.linalg.norm((P - tip) / np.array([1.3, 1, 1]), axis=1)) * (P[:, 1] < piv[1])
    q = P - piv
    y = q[:, 1] * math.cos(a) + q[:, 2] * math.sin(a)
    z = -q[:, 1] * math.sin(a) + q[:, 2] * math.cos(a)
    P = P + (np.stack([q[:, 0], y, z], 1) + piv - P) * wt[:, None]
    P[:, 2] += f["nose_up"] * wn
    # smooth bridge, side planes and alar creases (tip protected)
    tip = nose_landmarks(P, L)
    wb = np.exp(-(np.abs(P[:, 0]) / 0.034) ** 4) * sstep(tip[2] - 0.02, tip[2] - 0.008, P[:, 2]) * \
        sstep(eyez + 0.03, eyez + 0.01, P[:, 2]) * front
    wb *= 0.35 + 0.65 * sstep(0.006, 0.012, np.linalg.norm(P - tip, axis=1))
    P = taubin(P, edges_of(faces), np.clip(wb * f.get("nose_smooth", 0.85), 0, 0.9), 45)
    return P - co


def face_smooth3(co, faces, L, frames, ring, iters=40):
    """Curvature pass (FACE_BRIEF 3.4-3.5): mask-protected Taubin over cheeks, forehead, jaw, temples, neck and collar."""
    mo = L["mouth"]
    tip = nose_landmarks(co, L)
    hz = L["head"][2]
    w = sstep(hz - 0.26, hz - 0.16, co[:, 2])
    w = w * np.where(ring >= 0, sstep(5.0, 10.0, ring.astype(float)), 1.0)                     # protect lips
    w *= 0.25 + 0.75 * sstep(0.008, 0.02, np.linalg.norm(co - tip, axis=1))                    # nose tip mostly kept
    for F in frames:
        w *= sstep(1.3, 1.7, np.linalg.norm(co - F.C, axis=1) / F.R)                           # protect eyes/lids
    ear = sstep(0.085, 0.10, np.abs(co[:, 0])) * (np.abs(co[:, 2] - (frames[0].C[2] - 0.02)) < 0.07)
    w *= 1 - 0.6 * ear
    neck = sstep(mo[2] - 0.05, mo[2] - 0.09, co[:, 2])
    P = taubin(co, edges_of(faces), np.clip(w * (0.6 + 0.3 * neck), 0, 0.9), iters)
    # neck tendons / sternal notch: extra plain relaxation along the neck front
    wn = neck * sstep(hz - 0.26, hz - 0.2, co[:, 2]) * (co[:, 1] < L["head"][1] + 0.04)
    P = taubin(P, edges_of(faces), np.clip(wn * 0.9, 0, 0.9), 60)
    # crown / back of the skull: iron out the notch at the top
    ez = frames[0].C[2]
    wc = sstep(ez + 0.07, ez + 0.11, P[:, 2])
    P = taubin(P, edges_of(faces), np.clip(wc * 0.9, 0, 0.9), 90)
    return P - co


def expression_deltas3(co, L, jaw_w, ring, upper, hidden):
    """Expression keys on the clean head (additive deltas). Mouth corners come from the measured mouth half-width."""
    mo = L["mouth"]
    hw = L["mouth_hw"]
    eyez = L["eyes"]["Left"][2]
    pivot = np.array([0.0, L["eyes"]["Left"][1] + 0.075, eyez - 0.022])      # jaw hinge: just in front of the ear
    front = (co[:, 1] < L["head"][1] - 0.02).astype(float)
    out = {}

    def corner_lift(up, back, outw, cheek, lipthin=0.0, sides=(1, -1)):
        d = np.zeros_like(co)
        for sx in sides:
            cp = np.array([sx * hw, mo[1] + 0.012, mo[2] + 0.002])
            w = np.exp(-np.sum(((co - cp) / np.array([0.016, 0.024, 0.013])) ** 2, axis=1)) * front
            d[:, 2] += up * w
            d[:, 1] += back * w
            d[:, 0] += sx * outw * w
            ck = np.array([sx * (hw + 0.014), mo[1] + 0.002, mo[2] + 0.03])
            wc = np.exp(-np.sum(((co - ck) / np.array([0.024, 0.035, 0.022])) ** 2, axis=1)) * front
            d[:, 2] += cheek * wc
            d[:, 1] -= cheek * 0.6 * wc
        lw = np.exp(-(((co[:, 0]) / (hw * 0.7)) ** 2 + ((co[:, 2] - mo[2]) / 0.010) ** 2)) * front
        d[:, 2] += up * 0.22 * lw * (len(sides) / 2.0)
        d[:, 1] += lipthin * lw
        return d
    out["smile"] = corner_lift(0.0062, 0.0032, 0.0036, 0.0032, 0.0008)
    out["soft_smile"] = corner_lift(0.0030, 0.0015, 0.0014, 0.0013, 0.0)

    def jaw_open(deg):
        a = math.radians(deg)
        q = co - pivot
        y = q[:, 1] * math.cos(a) - q[:, 2] * math.sin(a)
        z = q[:, 1] * math.sin(a) + q[:, 2] * math.cos(a)
        rot = np.stack([q[:, 0], y, z], 1) + pivot
        return (rot - co) * jaw_w[:, None]
    out["open"] = jaw_open(10)
    d = jaw_open(5)
    lw = np.exp(-(((co[:, 0]) / (hw * 0.9)) ** 2 + ((co[:, 2] - mo[2]) / 0.016) ** 2)) * front
    d[:, 0] -= co[:, 0] * 0.30 * lw
    d[:, 1] -= 0.0040 * lw * np.exp(-(co[:, 0] / (hw * 0.5)) ** 2)
    out["O"] = d
    d = jaw_open(3.5)
    d[:, 0] += co[:, 0] * 0.12 * lw
    d[:, 1] += 0.0016 * lw * (np.abs(co[:, 0]) / hw)
    d += corner_lift(0.0014, 0.0010, 0.0, 0.0)
    out["E"] = d
    # surprised: small round opening; sad: corners down; wink / smirk: the character's left side only
    d = jaw_open(4.5)
    d[:, 0] -= co[:, 0] * 0.22 * lw
    d[:, 1] -= 0.0025 * lw * np.exp(-(co[:, 0] / (hw * 0.5)) ** 2)
    out["surprised"] = d
    out["sad"] = corner_lift(-0.0068, 0.0008, -0.0020, 0.0)      # no cheek drop: it uncovered the lower lid shells on the child
    out["wink"] = corner_lift(0.0036, 0.0018, 0.0016, 0.0034, sides=(1,))
    out["smirk"] = corner_lift(0.0088, 0.0036, 0.0042, 0.0042, sides=(1,)) + corner_lift(-0.0006, 0.0, 0.0, 0.0, sides=(-1,))
    return out


def toe_in(obs, F, deg):
    """Converge the gaze: rotate the eyeball parts about the eye centre towards the nose (parallel eyes read wall-eyed)."""
    a = math.radians(deg) * F.sx
    c, s_ = math.cos(a), math.sin(a)
    for o in obs:
        P = vco(o) - F.C
        Q = np.stack([P[:, 0] * c + P[:, 1] * s_, -P[:, 0] * s_ + P[:, 1] * c, P[:, 2]], 1) + F.C
        set_co(o, Q)


def ear_delta(co, faces, L, f=None):
    """Smaller, simpler ears set closer to the head (helix + one soft bowl)."""
    f = f or FACE
    eyez = L["eyes"]["Left"][2]
    hy = L["head"][1]
    P = co.copy()
    reg = (np.abs(P[:, 2] - (eyez - 0.022)) < 0.075) & (P[:, 1] > hy - 0.035) & (P[:, 1] < hy + 0.075)
    ax = np.abs(P[:, 0])
    side_x = np.percentile(ax[reg & (ax > 0.07)], 35) if (reg & (ax > 0.07)).any() else 0.1
    w = sstep(side_x - 0.002, side_x + 0.010, ax) * reg
    if w.max() <= 0:
        return np.zeros_like(co)
    for sx in (1, -1):
        m = (w > 0.5) & (np.sign(P[:, 0]) == sx)
        if not m.any():
            continue
        c = np.array([sx * side_x, P[m, 1].mean() - 0.004, P[m, 2].mean()])
        ws = w * (np.sign(P[:, 0]) == sx)
        q = P - c
        q2 = q * np.array([0.62, f["ear"], f["ear"]])
        P = P + (c + q2 - P) * ws[:, None]
    P = taubin(P, edges_of(faces), np.clip(w * 0.9, 0, 0.9), 12)
    return P - co


# ================================================================================================ creator shape keys (FACE_BRIEF 5)
def creator_deltas(co, L):
    """fs_* (face shape), ns_* (nose), ms_* (mouth) preset keys as soft fields on the finished head. Ids match
    kits/facestyle OPTIONS; the first option of each family (oval / button / full) is the base shape (zero key).
    All are narrow (clamped to the brief's ranges): every combination stays a soft U face."""
    mo, hw, hc = L["mouth"], L["mouth_hw"], L["head"]
    eyez = L["eyes"]["Left"][2]
    tip = nose_landmarks(co, L)
    x, y, z = co[:, 0], co[:, 1], co[:, 2]
    ax = np.abs(x)
    sg = np.sign(x)
    front = sstep(hc[1] + 0.02, hc[1] - 0.04, y)
    Z = lambda: np.zeros_like(co)
    out = {}

    def g(v, c, w):
        return np.exp(-((v - c) / w) ** 2)
    side = sstep(0.015, 0.05, ax)
    jawz = g(z, mo[2] - 0.004, 0.03)
    chinz = sstep(mo[2] - 0.012, mo[2] - 0.04, z) * sstep(mo[2] - 0.095, mo[2] - 0.06, z)
    chin_c = np.exp(-((x / 0.035) ** 2 + ((z - (mo[2] - 0.04)) / 0.022) ** 2)) * sstep(hc[1] - 0.04, hc[1] - 0.09, y)
    cheekz = g(z, eyez - 0.035, 0.03)
    # ---- face shape
    out["fs_oval"] = Z()
    d = Z(); d[:, 0] += sg * 0.0040 * jawz * side * front; d[:, 2] += 0.0030 * chin_c; out["fs_round"] = d
    d = Z(); d[:, 0] -= x * 0.10 * chinz * front; d[:, 0] += sg * 0.0015 * cheekz * side * front; out["fs_heart"] = d
    d = Z(); d[:, 0] += sg * 0.0045 * g(z, mo[2] - 0.022, 0.022) * side * front; out["fs_soft_square"] = d
    d = Z(); d[:, 2] -= 0.0050 * sstep(mo[2] + 0.02, mo[2] - 0.03, z) * sstep(mo[2] - 0.11, mo[2] - 0.06, z); out["fs_long_soft"] = d
    d = Z(); d[:, 0] += sg * 0.0038 * cheekz * side * front; out["fs_wide_cheek"] = d
    d = Z(); d[:, 0] -= x * 0.13 * chinz * front; d[:, 2] -= 0.0020 * chin_c; out["fs_pointed_soft"] = d
    d = Z(); d[:, 0] += sg * 0.0032 * g(z, mo[2] + 0.012, 0.035) * side * front; d[:, 1] -= 0.0015 * g(z, mo[2] + 0.012, 0.03) * g(ax, 0.045, 0.02) * front
    out["fs_full"] = d
    # ---- nose
    nreg = np.exp(-((x / 0.022) ** 2 + ((z - tip[2]) / 0.02) ** 2)) * (y < tip[1] + 0.03)
    ntip = np.exp(-np.sum(((co - tip) / np.array([0.012, 0.012, 0.010])) ** 2, axis=1))
    alae = g(ax, 0.012, 0.008) * g(z, tip[2] - 0.004, 0.010) * (y < tip[1] + 0.03)
    bridge = np.exp(-((x / 0.010) ** 2 + ((z - (tip[2] + 0.022)) / 0.014) ** 2)) * (y < tip[1] + 0.035)
    out["ns_button"] = Z()
    d = Z(); d[:, 2] += 0.0022 * ntip; d[:, 1] -= 0.0008 * ntip; out["ns_upturned"] = d
    d = Z(); d[:, 2] -= 0.0016 * ntip; d[:, 1] -= 0.0016 * bridge; out["ns_soft_straight"] = d
    d = Z(); base = tip + np.array([0, 0.012, -0.004]); d += (base - co) * (0.12 * nreg)[:, None]; out["ns_small_round"] = d
    d = Z(); d[:, 0] += sg * 0.0020 * alae; out["ns_wide_soft"] = d
    d = Z(); d[:, 0] += sg * 0.0030 * alae; d[:, 1] += 0.0015 * ntip + 0.0010 * bridge; out["ns_broad_flat"] = d
    d = Z(); d[:, 0] -= sg * 0.0018 * alae; out["ns_narrow"] = d
    d = Z(); d[:, 1] -= 0.0022 * bridge; d[:, 2] -= 0.0010 * ntip; out["ns_soft_aquiline"] = d
    # ---- mouth
    mreg = np.exp(-(((x) / (hw * 1.45)) ** 2 + ((z - mo[2]) / 0.022) ** 2) ** 1.5) * (y < mo[1] + 0.04)
    lipz = np.exp(-(((x) / (hw * 0.95)) ** 2 + ((z - mo[2]) / 0.016) ** 2) ** 1.5) * (y < mo[1] + 0.03)
    dzl = z - mo[2]
    up_l = lipz * (dzl > 0)
    lo_l = lipz * (dzl <= 0)
    corner = sum(np.exp(-(((x - s_ * hw) / 0.012) ** 2 + ((z - mo[2]) / 0.010) ** 2)) for s_ in (1, -1)) * (y < mo[1] + 0.04)

    def mouth(wk=1.0, hk=1.0, up_k=None, lo_k=None, corner_up=0.0, lo_fwd=0.0, bow=0.0):
        d = Z()
        d[:, 0] += x * (wk - 1) * mreg
        d[:, 2] += dzl * ((up_k or hk) - 1) * up_l + dzl * ((lo_k or hk) - 1) * lo_l
        d[:, 2] += corner_up * corner
        d[:, 1] -= lo_fwd * lo_l * g(x, 0, hw * 0.6)
        if bow:
            d[:, 2] += bow * (g(ax, hw * 0.22, hw * 0.12) - 0.8 * g(x, 0, hw * 0.10)) * np.exp(-((dzl - 0.008) / 0.006) ** 2) * (y < mo[1] + 0.02)
        return d
    out["ms_full"] = Z()
    out["ms_heart"] = mouth(wk=0.93, up_k=1.08, lo_k=1.10, bow=0.0012)
    out["ms_wide_smile"] = mouth(wk=1.10, corner_up=0.0016)
    out["ms_bow"] = mouth(wk=0.96, bow=0.0018)
    out["ms_round"] = mouth(wk=0.88, hk=1.12)
    out["ms_pouty"] = mouth(lo_k=1.16, lo_fwd=0.0015, wk=0.97)
    out["ms_thin"] = mouth(hk=0.80)
    out["ms_wide_full"] = mouth(wk=1.08, hk=1.12)
    return out


def build_teeth(co, L, mats):
    """Simple mouth interior, rigid to Head: an upper-teeth strip just behind the lips, a tongue hint and a dark warm
    back card. Hidden behind the closed lips; open / O / E / surprised reveal them."""
    mo, hw = L["mouth"], L["mouth_hw"]
    ring = L["ring"]
    seam = (ring == 0)
    xs = np.linspace(-0.80, 0.80, 21) * hw
    sy = np.array([co[seam & (np.abs(co[:, 0] - x_) < 0.006), 1].mean() if (seam & (np.abs(co[:, 0] - x_) < 0.006)).any() else np.nan for x_ in xs])
    ok = ~np.isnan(sy)
    sy = np.interp(xs, xs[ok], sy[ok])
    V, Fc, mi = [], [], []
    # upper teeth: a curved arch (dental arc in depth), rounded front (4 rows), scalloped biting edge = separate teeth,
    # shaded darker toward the corners and the gum line by vertex colour; small: only the lower ~4 mm ever shows
    nt = 6                                     # teeth across
    xs = np.linspace(-0.74, 0.74, nt * 4 + 1) * hw
    sy = np.interp(xs, np.linspace(-0.80, 0.80, 21) * hw, sy)
    u = xs / (0.74 * hw)
    arch = 0.013 * u ** 2
    ph = (np.arange(len(xs)) % 4) / 4.0      # 4 columns per tooth
    scal = 0.0014 * np.abs(np.sin(np.pi * ph))              # gaps between teeth dip up 0.9 mm
    groove = 0.0006 * (1 - np.abs(np.sin(np.pi * ph)))      # and sit a touch back
    size = 1.0 - 0.35 * np.abs(u) ** 1.5                    # shorter toward the molars
    rows = [(0.0060, 0.0064), (0.0015, 0.0044), (-0.0025, 0.0038), (-0.0058, 0.0046)]
    tcol = []
    for r_i, (dz_, dy_) in enumerate(rows):
        for i, x_ in enumerate(xs):
            edge = (r_i == len(rows) - 1)
            V.append((x_, sy[i] + dy_ + arch[i] + groove[i] + FACE.get("teeth_back", 0.0), mo[2] + 0.0005 + FACE.get("teeth_up", 0.0) + dz_ * size[i] + (scal[i] if edge else 0.0)))
            sh = (1 - 0.35 * abs(u[i]) ** 2) * (0.75 if r_i == 0 else 1.0) * (1 - 0.5 * (1 - abs(np.sin(np.pi * ph[i]))) ** 3)
            tcol.append((sh, sh * 0.985, sh * 0.96))
    n = len(xs)
    for j in range(len(rows) - 1):
        for i in range(n - 1):
            a_ = j * n + i
            Fc.append((a_, a_ + n, a_ + n + 1, a_ + 1))
            mi.append(0)
    # back card (dark warm cavity) and tongue hint
    base = len(V)
    yb = float(np.nanmin(sy)) + 0.020
    card = ((-0.86, 0.008), (0.86, 0.008), (0.80, -0.008), (0.50, -0.021), (0.0, -0.026), (-0.50, -0.021), (-0.80, -0.008))
    for kx_, z_ in card:
        V.append((kx_ * hw, yb - 0.006 * abs(kx_), mo[2] + z_))
    Fc.append(tuple(base + i for i in (0, 6, 5, 4, 3, 2, 1)))
    mi.append(1)
    # tongue hint: a soft rose mound low in the cavity
    tb = len(V)
    for kx_, z_, y_ in ((-0.50, -0.014, 0.016), (0.50, -0.014, 0.016), (0.40, -0.023, 0.012), (0.0, -0.026, 0.010), (-0.40, -0.023, 0.012)):
        V.append((kx_ * hw, float(np.nanmin(sy)) + y_ + 0.004, mo[2] + z_))
    Fc.append(tuple(tb + i for i in (0, 4, 3, 2, 1)))
    mi.append(2)
    o = mesh_obj("Teeth", np.array(V), Fc, None, mats, mi)
    col = np.ones((len(V), 3))
    col[:len(tcol)] = np.array(tcol)
    set_col(o, col)
    return o


def look_keys(obs, F, deg=16.0):
    """Eye-look keys on the eyeball parts (rigid to Head): look_l / look_r / look_u / look_d (character's left/right)."""
    for name, (yaw, pitch) in {"look_l": (deg, 0), "look_r": (-deg, 0), "look_u": (0, deg * 0.5), "look_d": (0, -deg * 0.6)}.items():
        ay, ap = math.radians(yaw), math.radians(pitch)
        for o in obs:
            P = vco(o) - F.C
            x = P[:, 0] * math.cos(ay) - P[:, 1] * math.sin(ay) * -1.0
            y = P[:, 1] * math.cos(ay) - P[:, 0] * math.sin(ay)
            z = P[:, 2]
            y2 = y * math.cos(ap) + z * math.sin(ap)
            z2 = z * math.cos(ap) - y * math.sin(ap)
            add_key(o, name, np.stack([x, y2, z2], 1) + F.C)
