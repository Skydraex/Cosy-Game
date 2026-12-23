"""Hearthvale hair kit core (bpy 4.2 headless).

Hair = a smooth scalp cap + 25-60 LOCKS. A lock is a smooth spline (Catmull-Rom through key points, i.e. a bezier
path) swept with a tapered, flattened lens profile (soft centre groove = 2 broad strands per lock) and a twist,
then subdivided once. Roots are sunk under the cap surface so locks grow out of it.

Coordinates: Blender, Z up, character faces -Y. Head shell coordinates (az, el, off):
  az = degrees around Z, 0 = front (-Y), +90 = character's LEFT (+X), 180 = back.  el = degrees above the head
  centre's horizontal plane.  off = metres outside the skin along the ray from the head centre.

Per-vertex data (exported):
  COLOR_0.rgb = baked painted value (dark roots -> light tips, inner layers darker, lock-to-lock +-5 %) - multiply by hair colour
  COLOR_0.a   = HAIR MASK (1 = recolour with hair_color, 0 = not hair)
  UV0 (TEXCOORD_0) = (along lock 0 root..1 tip, around profile 0..1)   -> tangent = strand direction (anisotropic highlight)
  UV1 (TEXCOORD_1) = (root->tip t, per-lock random 0..1)
"""
import os
import sys
import math
sys.path.insert(0, "/home/claude/tools/charart_pylib")
import numpy as np
import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = "/home/claude/hearthvale"
CACHE = ROOT + "/tools/charart/cache"
KIT = os.environ.get("HK_KIT", ROOT + "/assets/custom/characters/v2/kits/hair")   # HK_KIT=/tmp/x for scratch builds


def finish():
    sys.stdout.flush()
    os._exit(0)


# ---------------------------------------------------------------- scene / head
class Head:
    """Loads a v2 body .blend and builds head-shell + body-collision helpers."""

    def __init__(self, build="slim"):
        bpy.ops.wm.open_mainfile(filepath=f"{CACHE}/v2_body_{build}.blend")
        self.build = build
        self.arm = bpy.data.objects["Rig"]
        self.body = bpy.data.objects["Body"]
        for pb in self.arm.pose.bones:
            pb.location = (0, 0, 0)
            pb.rotation_quaternion = (1, 0, 0, 0)
            pb.scale = (1, 1, 1)
        if self.arm.animation_data:
            self.arm.animation_data.action = None
        bpy.context.view_layer.update()
        for m in bpy.data.materials:
            if m.name == "hair":
                m.name = "brow_hair"
        me = self.body.data
        co = np.zeros(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", co)
        self.co = co.reshape(-1, 3)
        nn = np.zeros(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("normal", nn)
        self.nrm = nn.reshape(-1, 3)
        polys = [tuple(p.vertices) for p in me.polygons]
        self.polys = polys
        self.bvh = BVHTree.FromPolygons([tuple(v) for v in self.co], polys)
        b = self.arm.data.bones
        self.head_bone = np.array(b["Head"].head_local)
        self.eye = np.array(b["LeftEye"].head_local)
        hv = self.co[self.co[:, 2] > self.eye[2] - 0.13]
        self.top = float(hv[:, 2].max())
        # cranium centre: mid of the skull depth at brow height, a bit below the eye-top midpoint
        zb = self.eye[2] + 0.06
        sl = self.co[np.abs(self.co[:, 2] - zb) < 0.006]
        self.C = np.array([0.0, (sl[:, 1].min() + sl[:, 1].max()) / 2 + 0.01, self.eye[2] + 0.06])
        self.scale = (self.top - self.eye[2]) / 0.171     # 1.0 on v2 slim; styles scale with it
        head_faces = [p for p in polys if all(self.co[i, 2] > self.eye[2] - 0.16 for i in p)]
        self.hbvh = BVHTree.FromPolygons([tuple(v) for v in self.co], head_faces)
        self._load_kit_head()
        self._build_shell()

    def _load_kit_head(self):
        """The in-game head is the eye/face kit head (kits/face/face_<build>.glb): its forehead and temples sit up to 1 cm
        outside this cached body head. Hair is fitted to whichever is further out, so no scalp cap ends up under skin."""
        self.kbvh = None
        path = f"{ROOT}/assets/custom/characters/v2/kits/face/face_{self.build}.glb"
        if not os.path.exists(path):
            return
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        vs, polys = [], []
        for o in new:
            if o.type == "MESH" and o.name.startswith("Head"):
                base = len(vs)
                mw = o.matrix_world
                vs += [tuple(mw @ v.co) for v in o.data.vertices]
                polys += [tuple(base + i for i in pl.vertices) for pl in o.data.polygons]
        if vs:
            self.kbvh = BVHTree.FromPolygons(vs, polys)
        for o in new:
            bpy.data.objects.remove(o, do_unlink=True)

    def kit_radius(self, d):
        """Distance from C to the kit head's outer surface along unit direction d (0 if no kit head / no hit)."""
        if self.kbvh is None:
            return 0.0
        d = Vector(d)
        hit = self.kbvh.ray_cast(Vector(self.C) + d * 0.6, -d, 0.6)
        return 0.6 - hit[3] if hit[0] is not None else 0.0

    def kit_clear(self, p, margin):
        """p pushed radially outward so it is at least `margin` outside the kit head (above the neck only)."""
        if self.kbvh is None:
            return p
        v = np.asarray(p, float) - self.C
        r = float(np.linalg.norm(v))
        if r < 1e-6 or v[2] / r < -0.86:          # down to ~60 deg below the cranium centre: kit ears, temples and cheeks beside the eyes (locks only)
            return p
        kr = self.kit_radius(v / r)
        # outer eye corners / temples: FaceStyle's runtime eye-shape keys move this area out a few mm (Pip fleck, AD r71)
        el = math.degrees(math.asin(max(-1.0, min(1.0, v[2] / r))))
        az = abs(math.degrees(math.atan2(v[0], -v[1])))
        if -48 < el < -12 and 42 < az < 100:
            margin = margin + 0.004 * self.scale
        if kr > 0 and r < kr + margin:
            return self.C + v / r * (kr + margin)
        return p

    # radius grid R(az, el) by ray casting from C, lightly smoothed
    def _build_shell(self):
        azs = np.arange(-180, 181, 3.0)
        els = np.arange(-75, 91, 3.0)
        R = np.zeros((len(els), len(azs)), np.float32)
        C = Vector(self.C)
        for i, el in enumerate(els):
            for j, az in enumerate(azs):
                d = Vector(self.dirv(az, el))
                hit = self.hbvh.ray_cast(C, d, 0.6)
                R[i, j] = hit[3] if hit[0] is not None else np.nan
                if el > -38:
                    kr = self.kit_radius(d)
                    if kr > 0 and not np.isnan(R[i, j]):
                        R[i, j] = max(R[i, j], kr)
        # fill misses (open neck) by nearest valid along el
        for j in range(R.shape[1]):
            col = R[:, j]
            good = ~np.isnan(col)
            if good.any():
                R[:, j] = np.interp(np.arange(len(col)), np.nonzero(good)[0], col[good])
        # light smoothing (ears/nose become soft bumps, not spikes)
        from scipy.ndimage import gaussian_filter
        Rs = gaussian_filter(R, 1.0, mode=("nearest", "wrap"))
        self.R_raw = R
        self.R = np.maximum(Rs, R * 0.0 + Rs)
        self.azs, self.els = azs, els

    @staticmethod
    def dirv(az, el):
        a, e = math.radians(az), math.radians(el)
        return (math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))

    def radius(self, az, el):
        az = ((az + 180) % 360) - 180
        el = min(max(el, -75), 90)
        fi = (el - self.els[0]) / 3.0
        fj = (az - self.azs[0]) / 3.0
        i0, j0 = int(min(max(math.floor(fi), 0), len(self.els) - 2)), int(min(max(math.floor(fj), 0), len(self.azs) - 2))
        ti, tj = fi - i0, fj - j0
        R = self.R
        return float((R[i0, j0] * (1 - tj) + R[i0, j0 + 1] * tj) * (1 - ti) + (R[i0 + 1, j0] * (1 - tj) + R[i0 + 1, j0 + 1] * tj) * ti)

    def S(self, az, el, off=0.0):
        """Shell point."""
        d = np.array(self.dirv(az, el))
        return self.C + d * (self.radius(az, el) + off * self.scale)

    def Sd(self, d, off=0.0):
        d = np.asarray(d, float)
        d = d / np.linalg.norm(d)
        el = math.degrees(math.asin(max(-1, min(1, d[2]))))
        az = math.degrees(math.atan2(d[0], -d[1]))
        return self.C + d * (self.radius(az, el) + off * self.scale)

    def azel(self, p):
        d = np.asarray(p) - self.C
        r = np.linalg.norm(d) + 1e-9
        el = math.degrees(math.asin(max(-1, min(1, d[2] / r))))
        az = math.degrees(math.atan2(d[0], -d[1]))
        return az, el, r

    def push_out(self, P, margin, skip=1, iters=4):
        """Move polyline points out of the body (BVH nearest + face normal) with smoothing."""
        P = P.copy()
        for _ in range(iters):
            moved = False
            for i in range(skip, len(P)):
                loc, nrm, idx, dist = self.bvh.find_nearest(Vector(P[i]), 0.5)
                if loc is None:
                    continue
                v = P[i] - np.array(loc)
                s = float(np.dot(v, np.array(nrm)))
                m = margin[i] if hasattr(margin, "__len__") else margin
                if s < m:
                    P[i] = np.array(loc) + np.array(nrm) * m
                    moved = True
                q = self.kit_clear(P[i], m)
                if q is not P[i]:
                    P[i] = q
                    moved = True
            if not moved:
                break
            # smooth (keep root)
            Q = P.copy()
            Q[skip:-1] = P[skip:-1] * 0.5 + (P[skip - 1:-2] + P[skip + 1:]) * 0.25
            P = Q
        return P


# ---------------------------------------------------------------- curves
def catmull(points, spacing):
    """Centripetal-ish Catmull-Rom through points, resampled by arc length."""
    P = np.asarray(points, np.float64)
    if len(P) < 2:
        return P
    ext = np.vstack([P[0] * 2 - P[1], P, P[-1] * 2 - P[-2]])
    dense = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for s in np.linspace(0, 1, 12, endpoint=False):
            s2, s3 = s * s, s * s * s
            dense.append(0.5 * ((2 * p1) + (-p0 + p2) * s + (2 * p0 - 5 * p1 + 4 * p2 - p3) * s2 + (-p0 + 3 * p1 - 3 * p2 + p3) * s3))
    dense.append(P[-1])
    D = np.array(dense)
    seg = np.linalg.norm(np.diff(D, axis=0), axis=1)
    L = np.concatenate([[0], np.cumsum(seg)])
    n = max(4, int(round(L[-1] / spacing)) + 1)
    ts = np.linspace(0, L[-1], n)
    return np.stack([np.interp(ts, L, D[:, k]) for k in range(3)], 1)


def path_length(P):
    return float(np.sum(np.linalg.norm(np.diff(P, axis=0), axis=1)))


# ---------------------------------------------------------------- locks
class Lock:
    def __init__(self, pts, width, flat=0.5, twist=0.0, tip=1.6, groove=0.22, layer=1.0, tone=None,
                 root_w=0.8, swell=0.0, spacing=0.02, collide=True, up=None, kind="lock", tie=False, tip_round=0.55,
                 tip_min=0.0):
        self.pts = np.asarray(pts, np.float64)
        self.width, self.flat, self.twist, self.tip, self.groove = width, flat, twist, tip, groove
        self.layer = layer          # 0 inner (darker) .. 1 outer
        self.tone = tone
        self.root_w, self.swell, self.spacing, self.collide, self.up = root_w, swell, spacing, collide, up
        self.kind = kind
        self.tip_round = tip_round
        self.tip_min = tip_min      # blunt soft point: the lock keeps at least this width until its last 5 %
        self.tie = tie


def width_profile(t, L):
    return None


def sweep(head, lk, rng, K=8):
    """Returns (verts, faces, attrs dict per-vertex) for one lock."""
    P = catmull(lk.pts, lk.spacing)
    n = len(P)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    t = t / max(t[-1], 1e-6)
    # width: root_w at root -> full by 15 % (+ optional mid swell) -> soft point at the tip
    w = lk.width * (lk.root_w + (1 - lk.root_w) * np.clip(t / 0.15, 0, 1) ** 0.7)
    w *= 1 + lk.swell * np.sin(np.pi * np.clip(t, 0, 1)) ** 2
    w *= np.clip(1 - t ** lk.tip, 0, 1) ** lk.tip_round
    if lk.tip_min > 0:
        w = np.maximum(w, np.minimum(lk.tip_min, lk.width) * np.clip((1 - t) / 0.05, 0, 1) ** 0.5)
    w = np.maximum(w, 0.0008)
    h = w * lk.flat
    if lk.collide:
        P = head.push_out(P, h * 0.5 + 0.0025, skip=2)
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-12
    if lk.up is not None:
        out = np.tile(np.asarray(lk.up, np.float64), (n, 1)) if np.ndim(lk.up) == 1 else np.asarray(lk.up)
    else:
        out = P - head.C
        below = P[:, 2] < head.C[2] - 0.06
        out[below, 2] *= 0.15
    out = out - T * np.sum(out * T, axis=1, keepdims=True)
    # parallel-transport fallback where out is degenerate
    for i in range(n):
        if np.linalg.norm(out[i]) < 1e-6:
            out[i] = out[i - 1] if i else np.cross(T[i], [1, 0, 0])
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    # smooth frame along the lock (avoid flips)
    for i in range(1, n):
        if np.dot(out[i], out[i - 1]) < 0:
            out[i] = -out[i]
    B = np.cross(T, out)
    phi = np.linspace(0, 2 * np.pi, K, endpoint=False)
    cx, sy = np.cos(phi), np.sin(phi)
    verts, side, ring_t = [], [], []
    for i in range(n):
        th = lk.twist * t[i]
        c, s = math.cos(th), math.sin(th)
        Ni = out[i] * c + B[i] * s
        Bi = -out[i] * s + B[i] * c
        for k in range(K):
            x = cx[k] * w[i] * 0.5
            yv = sy[k] * h[i] * 0.5
            if sy[k] > 0:
                yv *= 1 - lk.groove * math.exp(-(cx[k] / 0.3) ** 2)   # soft centre groove on the outer face
            verts.append(P[i] + Bi * x + Ni * yv)
            side.append(sy[k])
            ring_t.append(t[i])
    faces = []
    for i in range(n - 1):
        for k in range(K):
            a, b = i * K + k, i * K + (k + 1) % K
            faces.append((a, b, b + K, a + K))
    # caps
    root_c = len(verts)
    verts.append(P[0] - T[0] * w[0] * 0.15)
    side.append(0.0)
    ring_t.append(0.0)
    for k in range(K):
        faces.append((root_c, (k + 1) % K, k))
    tip_c = len(verts)
    verts.append(P[-1] + T[-1] * 0.004)
    side.append(0.0)
    ring_t.append(1.0)
    base = (n - 1) * K
    for k in range(K):
        faces.append((base + k, base + (k + 1) % K, tip_c))
    tone = lk.tone if lk.tone is not None else rng.uniform(-1, 1)
    nv = len(verts)
    attrs = {"hk_t": np.array(ring_t, np.float32), "hk_side": np.array(side, np.float32),
             "hk_tone": np.full(nv, tone, np.float32), "hk_layer": np.full(nv, lk.layer, np.float32),
             "hk_rand": np.full(nv, rng.uniform(0, 1), np.float32), "hk_around": None}
    around = []
    for i in range(n):
        for k in range(K):
            around.append(k / K)
    around += [0.5, 0.5]
    attrs["hk_around"] = np.array(around, np.float32)
    return np.array(verts), faces, attrs


def make_mesh(name, verts, faces, attrs):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    for k, v in attrs.items():
        a = me.attributes.new(k, "FLOAT", "POINT")
        a.data.foreach_set("value", v.astype(np.float32))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def build_locks(head, locks, name="Locks", seed=1, subdiv=1, K=8):
    rng = np.random.default_rng(seed)
    V, F, A = [], [], {}
    off = 0
    for lk in locks:
        v, f, a = sweep(head, lk, rng, K)
        V.append(v)
        F += [tuple(i + off for i in face) for face in f]
        for k, arr in a.items():
            A.setdefault(k, []).append(arr)
        off += len(v)
    ob = make_mesh(name, np.vstack(V), F, {k: np.concatenate(v) for k, v in A.items()})
    if subdiv:
        m = ob.modifiers.new("sub", "SUBSURF")
        m.levels = subdiv
        m.render_levels = subdiv
        m.boundary_smooth = "ALL"
        apply_mods(ob)
    shade_smooth(ob)
    return ob


# ---------------------------------------------------------------- cap
def build_cap(head, mask_fn, off=0.0045, name="Cap", relax=6):
    """Scalp cap: body head faces where mask_fn(az, el) > 0, offset out along normals, smooth hairline."""
    co, nrm = head.co, head.nrm
    ae = np.array([head.azel(p)[:2] for p in co])
    m = np.array([mask_fn(a, e) for a, e in ae])
    keep = [p for p in head.polys if any(m[i] > 0 for i in p) and all(co[i, 2] > head.eye[2] - 0.2 for i in p)]
    used = sorted({i for p in keep for i in p})
    remap = {old: new for new, old in enumerate(used)}
    V = co[used].astype(np.float64)
    # snap vertices outside the mask onto the hairline curve itself -> smooth hairline instead of a stepped quad edge
    for k, i in enumerate(used):
        if m[i] <= 0:
            az, el = ae[i]
            hl = el - m[i]
            V[k] = head.S(az, hl, 0.0)
    N = nrm[used].astype(np.float64)
    F = [tuple(remap[i] for i in p) for p in keep]
    bm = bmesh.new()
    for v in V:
        bm.verts.new(v)
    bm.verts.ensure_lookup_table()
    for f in F:
        try:
            bm.faces.new([bm.verts[i] for i in f])
        except ValueError:
            pass
    # remove small islands / dangling
    # relax the boundary loop (smooth hairline), then reproject to skin + offset
    for _ in range(relax):
        bm.verts.ensure_lookup_table()
        bnd = [v for v in bm.verts if v.is_boundary]
        newpos = {}
        for v in bnd:
            nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(nb) == 2:
                newpos[v.index] = v.co * 0.4 + (nb[0].co + nb[1].co) * 0.3
        for i, p in newpos.items():
            bm.verts[i].co = p
    # densify (2x Catmull-Clark) so the cap is smooth, then re-project onto the skin + offset
    tmp = bpy.data.meshes.new(name + "_tmp")
    bm.to_mesh(tmp)
    bm.free()
    tob = bpy.data.objects.new(name + "_tmp", tmp)
    bpy.context.scene.collection.objects.link(tob)
    sub = tob.modifiers.new("sub", "SUBSURF")
    sub.levels = 2
    sub.boundary_smooth = "PRESERVE_CORNERS"
    apply_mods(tob)
    bm = bmesh.new()
    bm.from_mesh(tob.data)
    bpy.data.objects.remove(tob, do_unlink=True)
    bm.verts.ensure_lookup_table()
    dist = np.full(len(bm.verts), 99, np.int32)
    front = [v.index for v in bm.verts if v.is_boundary]
    for i in front:
        dist[i] = 0
    d = 0
    while front and d < 8:
        nxt = []
        for i in front:
            for e in bm.verts[i].link_edges:
                o = e.other_vert(bm.verts[i]).index
                if dist[o] > d + 1:
                    dist[o] = d + 1
                    nxt.append(o)
        front = nxt
        d += 1
    for v in bm.verts:
        loc, nr, idx, dd = head.bvh.find_nearest(v.co, 0.2)
        f = min(dist[v.index], 6) / 6.0
        o = max(off * (0.85 + 0.15 * f), 0.0048)     # thick right up to the hairline: the in-game head (face shapes) must never poke through
        # smooth (vertex-normal interpolated) direction instead of the flat face normal
        poly = head.polys[idx]
        nsm = head.nrm[list(poly)].mean(0)
        nsm /= np.linalg.norm(nsm) + 1e-9
        v.co = Vector(head.kit_clear(np.array(Vector(loc) + Vector(nsm) * o), max(o, 0.004)))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    nv = len(me.vertices)
    cco = np.zeros(nv * 3, np.float32)
    me.vertices.foreach_get("co", cco)
    cae = np.array([head.azel(p)[:2] for p in cco.reshape(-1, 3)])
    flow = np.clip((90.0 - cae[:, 1]) / 160.0, 0, 1)          # 0 at the crown -> 1 at the nape: strand direction
    vals = {"hk_t": 0.02 + 0.08 * flow, "hk_side": np.ones(nv), "hk_tone": np.zeros(nv), "hk_layer": np.full(nv, 0.15),
            "hk_rand": np.full(nv, 0.5), "hk_around": (cae[:, 0] + 180.0) / 360.0}
    for k, val in vals.items():
        a = me.attributes.new(k, "FLOAT", "POINT")
        a.data.foreach_set("value", np.asarray(val, np.float32))
    shade_smooth(ob)
    return ob


# ---------------------------------------------------------------- utils
def apply_mods(ob):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects:
        o.select_set(False)
    ob.select_set(True)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def shade_smooth(ob):
    for p in ob.data.polygons:
        p.use_smooth = True


def join(obs, name):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob


def attr(ob, k):
    me = ob.data
    a = me.attributes[k]
    v = np.zeros(len(me.vertices), np.float32)
    a.data.foreach_get("value", v)
    return v


def vco(ob):
    v = np.zeros(len(ob.data.vertices) * 3, np.float32)
    ob.data.vertices.foreach_get("co", v)
    return v.reshape(-1, 3)


def set_vco(ob, co):
    ob.data.vertices.foreach_set("co", co.astype(np.float32).reshape(-1))
    ob.data.update()


# ---------------------------------------------------------------- shading -> vertex colour + UVs
def bake_colors(ob, mask=1.0, root=0.58, tip=1.0, ao_head=None, tone_amp=0.05):
    """Painted value: smooth root->tip gradient, inner layers darker, lock underside darker, +-5 % per lock."""
    t = attr(ob, "hk_t")
    side = attr(ob, "hk_side")
    tone = attr(ob, "hk_tone")
    layer = attr(ob, "hk_layer")
    g = t ** 0.7
    g = g * g * (3 - 2 * g)
    v = root + (tip - root) * g
    v *= 0.80 + 0.20 * np.clip(layer, 0, 1)
    v *= 0.90 + 0.10 * np.clip(side * 0.5 + 0.5, 0, 1)
    v *= 1 + tone_amp * tone
    if ao_head is not None:
        co = vco(ob)
        v *= ao_head(co)
    v = np.clip(v, 0.0, 1.0)
    n = len(v)
    me = ob.data
    for c in list(me.color_attributes):
        me.color_attributes.remove(c)
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    rgba = np.stack([v, v, v, np.full(n, mask, np.float32)], 1)
    ca.data.foreach_set("color", rgba.reshape(-1).astype(np.float32))
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = me.color_attributes.find("Col")


def set_uvs(ob):
    me = ob.data
    for u in list(me.uv_layers):
        me.uv_layers.remove(u)
    t = attr(ob, "hk_t")
    ar = attr(ob, "hk_around")
    rnd = attr(ob, "hk_rand")
    li = np.zeros(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", li)
    uv0 = me.uv_layers.new(name="UVMap")
    a = ar[li].copy()
    # fix wrap seams per face (around coordinate jumping 0.9 -> 0.0)
    ps = np.zeros(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_start", ps)
    pt = np.zeros(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_total", pt)
    for s, c in zip(ps, pt):
        seg = a[s:s + c]
        if seg.max() - seg.min() > 0.5:
            seg[seg < 0.5] += 1.0
            a[s:s + c] = seg
    uv0.data.foreach_set("uv", np.stack([t[li], a], 1).astype(np.float32).reshape(-1))
    uv1 = me.uv_layers.new(name="UVData")
    uv1.data.foreach_set("uv", np.stack([t[li], rnd[li]], 1).astype(np.float32).reshape(-1))
    me.uv_layers.active = uv0
    uv0.active_render = True


# ---------------------------------------------------------------- materials (render preview + glTF names)
def hair_material(color=(0.30, 0.13, 0.06), name="hair"):
    """Preview/Cycles material. glTF keeps the NAME (colour role) - the game uses kits/hair/hair_kit.gdshader."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    rgb = nt.nodes.new("ShaderNodeRGB")
    rgb.name = "HairColor"
    rgb.outputs[0].default_value = (*color, 1)
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    nt.links.new(rgb.outputs[0], mul.inputs[6])
    nt.links.new(vc.outputs[0], mul.inputs[7])
    nt.links.new(mul.outputs[2], bs.inputs["Base Color"])
    tan = nt.nodes.new("ShaderNodeTangent")
    tan.direction_type = "UV_MAP"
    tan.uv_map = "UVMap"
    nt.links.new(tan.outputs[0], bs.inputs["Tangent"])
    bs.inputs["Roughness"].default_value = 0.42
    bs.inputs["Anisotropic"].default_value = 0.75
    bs.inputs["Specular IOR Level"].default_value = 0.55
    bs.inputs["Coat Weight"].default_value = 0.12
    bs.inputs["Coat Roughness"].default_value = 0.35
    bs.inputs["Sheen Weight"].default_value = 0.15
    nt.links.new(bs.outputs[0], out.inputs[0])
    return m


def tie_material(color=(0.55, 0.12, 0.14), name="secondary"):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*color, 1)
    bs.inputs["Roughness"].default_value = 0.6
    return m


def assign(ob, mat):
    ob.data.materials.clear()
    ob.data.materials.append(mat)


# ---------------------------------------------------------------- skinning / export
def skin_head(ob, arm, weights=None):
    """Rigid to Head (default) or explicit {bone: weights}."""
    ob.parent = arm
    md = ob.modifiers.new("Armature", "ARMATURE")
    md.object = arm
    n = len(ob.data.vertices)
    if weights is None:
        weights = {"Head": np.ones(n, np.float32)}
    tot = np.zeros(n, np.float32)
    for w in weights.values():
        tot += w
    tot = np.maximum(tot, 1e-6)
    for bone, w in weights.items():
        vg = ob.vertex_groups.new(name=bone)
        w = w / tot
        idx = np.nonzero(w > 0.004)[0]
        for val in np.unique(np.round(w[idx], 3)):
            sel = idx[np.round(w[idx], 3) == val]
            vg.add([int(i) for i in sel], float(val), "REPLACE")


def export_glb(path, arm, obs):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for o in bpy.context.selected_objects:
        o.select_set(False)
    arm.select_set(True)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=path, use_selection=True, export_animations=False, export_skins=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_tangents=True, export_normals=True,
        export_texcoords=True, export_influence_nb=4, export_yup=True, export_apply=False,
        export_materials="EXPORT", export_image_format="NONE", export_morph=False)


def tri_count(obs):
    return sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons)


def ao_from_head(head, near=0.004, far=0.04, lo=0.70):
    def fn(co):
        out = np.ones(len(co), np.float32)
        for i, p in enumerate(co):
            loc, nr, idx, d = head.bvh.find_nearest(Vector(p), 0.2)
            if loc is not None:
                s = min(max((d - near) / (far - near), 0.0), 1.0)
                out[i] = lo + (1 - lo) * s * s * (3 - 2 * s)
        return out
    return fn


def hat_plane_z(head, y):
    """Hat line: everything above it is pressed onto the skull under a hat. Nearly level (the straw hat's crown
    comes down to ~1.3 cm above the cranium centre at the front; a sloped line left full-volume hair inside its band)."""
    s = head.scale
    return head.C[2] + 0.004 * s - (y - head.C[1]) * 0.06


def _hairline_front(az):
    """Front hairline elevation (deg) of the full cap, for |az| < 60 (same table as hk_styles.FULL)."""
    return float(np.interp(abs(az), [0, 30, 55, 75], [20, 17, 6, -10]))


def squash_for_hat(head, ob, keep_off=0.005, blend=0.05, band=0.06, tuck=0.6):
    """Hat-compatible variant: everything above the hat line is pressed onto the skull (hidden by the hat), with a soft
    blend below it so locks emerge from under the brim. In a `band` below the line the hair is also tucked in toward the
    skull (`tuck` of its extra volume), so it does not bulge out sideways under a beanie cuff or form a hard shelf
    under the back of a cap."""
    co = vco(ob).astype(np.float64)
    out = co.copy()
    for i, p in enumerate(co):
        zh = hat_plane_z(head, p[1])
        az, el, r = head.azel(p)
        if el < -70:
            continue
        # fringe hanging over the forehead below the hairline keeps its stand-off: pressed flat, the gaps between fringe
        # pieces opened onto bare forehead (Pip under the bear hat, AD r71); it sits under the brim anyway
        fringe = abs(az) < 32 and el < _hairline_front(az) - 2.0
        R = head.radius(az, el)
        off = r - R
        if off <= keep_off:
            continue
        if fringe:          # keep 40 % of the stand-off: pieces still overlap, but stay under the brim
            tgt = head.C + (p - head.C) / r * (R + keep_off + (off - keep_off) * 0.4)
            out[i] = tgt
            continue
        f = (p[2] - (zh - blend)) / blend
        if f > 0:
            f = min(f, 1.0)
            f = f * f * (3 - 2 * f)
            new_off = keep_off + (off - keep_off) * 0.15
        else:
            g = (p[2] - (zh - blend - band)) / band
            if g <= 0:
                continue
            g = g * g * (3 - 2 * g)
            f = g
            new_off = keep_off + (off - keep_off) * (1 - tuck)
        tgt = head.C + (p - head.C) / r * (R + new_off)
        out[i] = p * (1 - f) + tgt * f
    set_vco(ob, out)


def clear_head(head, ob, margin=0.005, smooth=3, max_push=0.009):
    """Final per-VERTEX clearance: every hair vertex above the neck is moved radially out to at least `margin` outside the
    in-game kit head (and the body head). Lock clearance before this was only enforced on lock centrelines, so twisted lock
    surfaces could sit 0-0.5 mm off the skin and the head poked through in game (Pip fleck, AD round 71)."""
    co = vco(ob).astype(np.float64)
    v = co - head.C
    r = np.linalg.norm(v, axis=1)
    d = v / np.maximum(r, 1e-9)[:, None]
    push = np.zeros(len(co))
    for i in range(len(co)):
        if r[i] < 1e-6 or d[i, 2] < -0.86:
            continue
        kr = head.kit_radius(d[i])
        az, el = math.degrees(math.atan2(d[i, 0], -d[i, 1])), math.degrees(math.asin(max(-1.0, min(1.0, d[i, 2]))))
        R = max(kr, head.radius(az, el))
        need = R + margin * head.scale - r[i]
        if 0 < need < max_push * head.scale:   # deeper = hair meant to sit behind a visible ear (short styles); ear-covering styles push further
            push[i] = need
    if smooth and push.any():
        me = ob.data
        nb = [[] for _ in range(len(co))]
        for e in me.edges:
            a_, b_ = e.vertices
            nb[a_].append(b_)
            nb[b_].append(a_)
        for _ in range(smooth):
            p2 = push.copy()
            for i in np.nonzero(push > 0)[0]:
                for j in nb[i]:
                    p2[j] = max(p2[j], push[i] * 0.5)
            push = p2
    moved = int((push > 1e-5).sum())
    set_vco(ob, co + d * push[:, None])
    print("clear_head moved", moved, "verts, max", round(float(push.max()) * 1000, 1), "mm")
    return moved


def decimate_to(ob, target):
    n = tri_count([ob])
    if n <= target:
        return
    m = ob.modifiers.new("dec", "DECIMATE")
    m.decimate_type = "COLLAPSE"
    m.ratio = target / n
    m.use_collapse_triangulate = False
    apply_mods(ob)
    shade_smooth(ob)


# ---------------------------------------------------------------- spring-bone variant (optional secondary motion)
SECTORS = (("L", 75.0), ("R", -75.0), ("B", 180.0))


def _sector_weights(head, co):
    az = np.degrees(np.arctan2(co[:, 0] - head.C[0], -(co[:, 1] - head.C[1])))
    sw = {}
    for name, a in SECTORS:
        d = np.abs(((az - a + 180) % 360) - 180)
        sw[name] = np.clip(1 - (d - 45) / 35, 0, 1)
    tot = sum(sw.values()) + 1e-6
    return {k: v / tot for k, v in sw.items()}


def add_spring(head, arm, obs, z_start=None, nseg=3, min_verts=400):
    """Adds chains Hair<S>_1..n (children of Head, down through the hanging hair of each sector L/R/B) and re-weights
    every object in `obs`: Head near the scalp, blending down the chain. Returns the chain table for hair_kit.json."""
    co0 = vco(obs[0]).astype(np.float64)
    z0 = z_start if z_start is not None else head.eye[2] - 0.06
    sw0 = _sector_weights(head, co0)
    hang = co0[:, 2] < z0
    found = []
    for name, a in SECTORS:
        sel = hang & (sw0[name] > 0.5)
        if sel.sum() < min_verts:
            continue
        pts = co0[sel]
        L = z0 - pts[:, 2].min()
        joints = []
        for i in range(nseg + 1):
            zc = z0 - L * i / nseg
            band = pts[np.abs(pts[:, 2] - zc) < max(0.02, L / nseg * 0.4)]
            c = band.mean(0) if len(band) else np.array([joints[-1][0], joints[-1][1], zc])
            c[2] = zc
            joints.append(c)
        found.append((name, joints, L))
    bpy.context.view_layer.objects.active = arm
    for o in bpy.context.selected_objects:
        o.select_set(False)
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    chains = []
    for name, joints, L in found:
        parent = eb["Head"]
        bnames = []
        for i in range(nseg):
            b = eb.new(f"Hair{name}_{i + 1}")
            b.head = Vector(joints[i])
            b.tail = Vector(joints[i + 1])
            b.parent = parent
            b.use_connect = i > 0
            b.use_deform = True
            parent = b
            bnames.append(b.name)
        chains.append({"name": f"Hair{name}", "bones": bnames, "joints_blender": [[round(float(x), 4) for x in j] for j in joints],
                       "parent": "Head"})
    bpy.ops.object.mode_set(mode="OBJECT")
    for ob in obs:
        co = vco(ob).astype(np.float64)
        sw = _sector_weights(head, co)
        weights = {}
        taken = np.zeros(len(co))
        for (name, joints, L), ch in zip(found, chains):
            seg = L / nseg
            s = np.clip(z0 - co[:, 2], 0, None) / seg
            head_w = 1 - np.clip(s / 0.8, 0, 1) ** 1.5
            for i, bn in enumerate(ch["bones"]):
                mid = i + 0.5
                wb = np.clip(1 - np.abs(s - mid), 0, 1)
                if i == nseg - 1:
                    wb = np.where(s > mid, 1.0, wb)
                if i == 0:
                    wb = np.where(s < mid, 1.0, wb)
                weights[bn] = wb * (1 - head_w) * sw[name]
                taken += weights[bn]
        weights["Head"] = np.clip(1 - taken, 0, 1)
        for vg in list(ob.vertex_groups):
            ob.vertex_groups.remove(vg)
        for m in list(ob.modifiers):
            ob.modifiers.remove(m)
        skin_head(ob, arm, weights)
    return chains


def remove_spring(arm):
    bpy.context.view_layer.objects.active = arm
    for o in bpy.context.selected_objects:
        o.select_set(False)
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for b in list(arm.data.edit_bones):
        if b.name.startswith("Hair"):
            arm.data.edit_bones.remove(b)
    bpy.ops.object.mode_set(mode="OBJECT")
