"""Wardrobe v3: clean-topology clothing for the v2 humanoid bodies (replaces the voxel garments of clothing2.py for the
pieces listed in REGISTRY).

Why: the voxel garments had ragged material borders, no thickness and nearest-body weights (legs through skirts).
How:
  * fitted pieces (bodice, sweater, tee, trousers) are cut out of the body's own quad mesh with plane cuts (straight hems),
    pushed off the body, relaxed, then given thickness (solidify) and a small hem bevel. They inherit the body's skin
    weights exactly, so they follow every pose like the skin does.
  * hanging pieces (skirt, apron, waistband, straps) are lofted grids with analytic weights (hips -> thighs -> a little shin).
  * every piece writes `mask` zones (convex regions in rest space) = the skin it covers; the game removes those body
    triangles (assets/custom/characters/v2/wardrobe.gd), so covered skin can never poke through.
  * UVs are in metres/0.2 (one Materials-library fabric tile = 0.2 m), so fabric_* textures tile without stretching.

Run:  python tools/charart/wardrobe.py <build|all> [id ...]     (builds: slim sturdy soft elder child)
Out:  assets/custom/characters/v2/<slot>/[<build>/]<id>.glb + tools/charart/cache/meta3/<build>_<slot>_<id>.json
"""
import sys
import os
import json
import glob
import math
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from mathutils import Vector
import cc
import fit2

OUT2 = cc.OUT + "/v2"
META = cc.ROOT + "/tools/charart/cache/meta3"
TILE = 0.2
BUILDS = ("slim", "sturdy", "soft", "elder", "child", "slim_m", "sturdy_m", "elder_m")


def sm(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def unit(v):
    v = np.asarray(v, np.float64)
    return v / (np.linalg.norm(v) + 1e-12)


# ====================================================================== context
class Ctx:
    def __init__(self, build):
        self.build = build
        self.arm, self.body = fit2.open_body(build)
        self.L = fit2.landmarks(self.arm)
        self.sdf = fit2.body_sdf(self.body)
        self.co = cc.vcoords(self.body)
        L = self.L
        self.h = float(self.co[:, 2].max())
        self.k = self.h / 1.8686           # size factor relative to slim: distances are "slim metres" x k
        self.sx = abs(float(L["shoulder"][0]))
        self.cy = float(L["chest"][1])
        self.mask = []
        # natural waist = narrowest torso slice between hips and chest
        zs = np.linspace(L["spine"][2] + 0.01, L["chest"][2] + 0.04, 24)
        ws = [self.half_width(z) for z in zs]
        self.waist_z = float(zs[int(np.argmin(ws))])

    def half_width(self, z, band=0.012):
        s = self.co[(np.abs(self.co[:, 2] - z) < band) & (np.abs(self.co[:, 0]) < self.sx * 0.98)]
        return float(np.abs(s[:, 0]).max()) if len(s) else 0.15

    def grad(self, P, e=0.003):
        g = np.zeros_like(P, dtype=np.float64)
        for a in range(3):
            d = np.zeros(3)
            d[a] = e
            g[:, a] = self.sdf((P + d).astype(np.float32)) - self.sdf((P - d).astype(np.float32))
        return g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-9)

    def ring(self, z, clear, n=64, c=None, rmax=0.5):
        """Outer envelope of the body slice at height z (+clear): radii (n,) around centre c, angle 0 = front (-Y)."""
        c = c or (0.0, self.cy)
        th = np.linspace(0, 2 * np.pi, n, endpoint=False)
        dx, dy = np.sin(th), -np.cos(th)
        rs = np.linspace(rmax, 0.0, 126)
        P = np.stack([c[0] + rs[None, :] * dx[:, None], c[1] + rs[None, :] * dy[:, None], np.full((n, len(rs)), z)], -1)
        d = self.sdf(P.astype(np.float32)) - clear
        inside = d < 0
        first = np.argmax(inside, axis=1)
        none = ~inside.any(1)
        r = np.zeros(n)
        for i in range(n):
            j = first[i]
            if none[i]:
                continue                      # ray misses the body (gap between the legs)
            if j == 0:
                r[i] = rs[0]
                continue
            d0, d1 = d[i, j - 1], d[i, j]
            r[i] = rs[j - 1] + (rs[j] - rs[j - 1]) * float(np.clip(d0 / (d0 - d1 + 1e-9), 0, 1))
        return r

    def front_y(self, x, z, clear):
        ys = np.linspace(-0.45, self.cy, 160)
        P = np.stack([np.full_like(ys, x), ys, np.full_like(ys, z)], -1).astype(np.float32)
        d = self.sdf(P) - clear
        j = int(np.argmax(d < 0))
        if j == 0:
            return float(ys[-1])
        return float(ys[j - 1] + (ys[j] - ys[j - 1]) * (d[j - 1] / (d[j - 1] - d[j] + 1e-9)))

    # mask zones: list of planes (nx, ny, nz, d) with inside = n.p + d < 0
    def mask_box(self, lo, hi, extra=()):
        pl = []
        for a in range(3):
            if lo[a] is not None:
                n = [0, 0, 0]
                n[a] = -1
                pl.append((*n, lo[a]))
            if hi[a] is not None:
                n = [0, 0, 0]
                n[a] = 1
                pl.append((*n, -hi[a]))
        self.mask.append([[round(float(x), 5) for x in p] for p in (*pl, *extra)])


def plane(co, no):
    no = unit(no)
    return (*no, -float(np.dot(no, co)))


# ====================================================================== mesh helpers
def new_object(name, verts, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, v)) for v in verts], [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def shell_from_body(cx, name, broad, cuts):
    """Copy of the body faces inside `broad`, trimmed by plane cuts.
    cuts: dicts {co, no, within(center)->bool (optional), clear (default True)}; the +normal side is removed."""
    src = cx.body
    ob = src.copy()
    ob.data = src.data.copy()
    ob.name = name
    if ob.name not in bpy.context.scene.collection.objects:
        bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.clear()
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    dead = [f for f in bm.faces if not broad(np.array(f.calc_center_median()))]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    for c in cuts:
        within = c.get("within")
        faces = [f for f in bm.faces if within is None or within(np.array(f.calc_center_median()))]
        geom = set(faces)
        for f in faces:
            geom.update(f.edges)
            geom.update(f.verts)
        bmesh.ops.bisect_plane(bm, geom=list(geom), dist=1e-5, plane_co=Vector(c["co"]), plane_no=Vector(unit(c["no"])),
                               clear_outer=c.get("clear", True), clear_inner=False)
    for c in cuts:
        if c.get("purge") is not None:
            dead = [f for f in bm.faces if c["purge"](np.array(f.calc_center_median()))]
            bmesh.ops.delete(bm, geom=dead, context="FACES")
    # the plane cuts leave sliver triangles next to the body's own edge loops; solidify/bevel turn those into spikes
    # (the "zigzag fragments" at collars and hems), so weld them away
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0015 * cx.k)
    # drop small islands (fingers, head bits left behind by the cuts)
    bm.verts.index_update()
    seen = set()
    islands = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        isl = []
        seen.add(v.index)
        while stack:
            a = stack.pop()
            isl.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b.index not in seen:
                    seen.add(b.index)
                    stack.append(b)
        islands.append(isl)
    big = max(len(i) for i in islands)
    for isl in islands:
        if len(isl) < big * 0.12:
            bmesh.ops.delete(bm, geom=isl, context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()
    return ob


def adjacency(ob):
    me = ob.data
    ev = np.zeros(len(me.edges) * 2, np.int32)
    me.edges.foreach_get("vertices", ev)
    ev = ev.reshape(-1, 2)
    cnt = {}
    for p in me.polygons:
        for k in p.edge_keys:
            cnt[k] = cnt.get(k, 0) + 1
    border = np.zeros(len(me.vertices), bool)
    bedges = []
    for (a, b), c in cnt.items():
        if c == 1:
            border[a] = border[b] = True
            bedges.append((a, b))
    return ev, border, np.array(bedges, np.int32).reshape(-1, 2)


def relax(co, ev, border, bedges, f=0.5):
    n = len(co)
    acc = np.zeros_like(co)
    cnt = np.zeros(n)
    for a, b in ((0, 1), (1, 0)):
        np.add.at(acc, ev[:, a], co[ev[:, b]])
        np.add.at(cnt, ev[:, a], 1)
    avg = acc / np.maximum(cnt, 1)[:, None]
    if len(bedges):
        accb = np.zeros_like(co)
        cntb = np.zeros(n)
        for a, b in ((0, 1), (1, 0)):
            np.add.at(accb, bedges[:, a], co[bedges[:, b]])
            np.add.at(cntb, bedges[:, a], 1)
        avg[border] = (accb / np.maximum(cntb, 1)[:, None])[border]
    return co + (avg - co) * f


def fit_off_body(cx, ob, tfun, iters=14, snaps=()):
    """Push the shell off the body to clearance tfun(rest co) and relax it into a smooth draped surface.
    snaps: planes (co, no) whose border verts stay on the plane (straight hems)."""
    co = cc.vcoords(ob).astype(np.float64)
    nn = cc.vnormals(ob).astype(np.float64)
    ev, border, bedges = adjacency(ob)
    # trim bands (collar, cuffs, ribs) are defined by planes in REST space: remember the rest coordinates so the band
    # tests still use them after the cloth has been pushed and relaxed (otherwise the band borders come out as staircases)
    fc = np.zeros(len(ob.data.polygons) * 3, np.float32)
    ob.data.polygons.foreach_get("center", fc)
    REST[ob.name] = (co.astype(np.float32).copy(), fc.reshape(-1, 3).copy())
    onp = []
    for pc, pn in snaps:
        pn = unit(pn)
        d = (co - np.asarray(pc, np.float64)) @ pn
        onp.append((border & (np.abs(d) < 0.003), np.asarray(pc, np.float64), pn))
    t = tfun(co)
    co = co + nn * t[:, None]
    for it in range(iters):
        co = relax(co, ev, border, bedges, 0.5)
        for _ in range(2):
            d = cx.sdf(co.astype(np.float32)).astype(np.float64)
            lack = np.clip(t - d, 0, 0.03)
            co = co + cx.grad(co) * lack[:, None]
        for m, pc, pn in onp:
            d = (co[m] - pc) @ pn
            co[m] -= d[:, None] * pn[None, :]
    # last: even out the open edges themselves (no push-out here), so collars, cuffs and hems are clean curves
    for _ in range(10):
        co2 = relax(co, ev, border, bedges, 0.5)
        co[border] = co2[border]
        # smoothing a closed edge shrinks it: put the edge back out to its clearance
        cb = co[border]
        lack = np.clip(t[border] - cx.sdf(cb.astype(np.float32)).astype(np.float64), 0, 0.03)
        co[border] = cb + cx.grad(cb) * lack[:, None]
        for m, pc, pn in onp:
            d = (co[m] - pc) @ pn
            co[m] -= d[:, None] * pn[None, :]
    cc.set_vcoords(ob, co.astype(np.float32))
    return ob


REST = {}


def raise_band(ob, pred, amount):
    """Step a trim band (cuff, rib, collar) outwards along the normals; pred(rest co)->bool for verts inside the band."""
    co = cc.vcoords(ob)
    nn = cc.vnormals(ob)
    m = pred(REST[ob.name][0] if ob.name in REST else co)
    co[m] += nn[m] * amount
    cc.set_vcoords(ob, co)


def set_mats(ob, fn):
    """fn(face centres (N,3)) -> array of role names."""
    me = ob.data
    n = len(me.polygons)
    c = np.zeros(n * 3, np.float32)
    me.polygons.foreach_get("center", c)
    if ob.name in REST and len(REST[ob.name][1]) == n:
        c = REST[ob.name][1]
    roles = np.asarray(fn(c.reshape(-1, 3)), dtype=object)
    names = []
    for r in roles:
        if r not in names:
            names.append(r)
    me.materials.clear()
    for r in names:
        me.materials.append(cc.material(r))
    me.polygons.foreach_set("material_index", np.array([names.index(r) for r in roles], np.int32))
    me.update()


def one_mat(ob, role):
    set_mats(ob, lambda c: np.full(len(c), role, dtype=object))


def thicken(ob, thickness=0.004, bevel=0.0012):
    m = ob.modifiers.new("solid", "SOLIDIFY")
    m.thickness = thickness
    m.offset = 1.0
    m.use_rim = True
    m.use_even_offset = False
    if bevel > 0:
        b = ob.modifiers.new("bevel", "BEVEL")
        b.width = bevel
        b.segments = 2
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(55)
    cc.select_only(ob)
    for m in list(ob.modifiers):
        if m.type != "ARMATURE":
            bpy.ops.object.modifier_apply(modifier=m.name)
    cc.shade_smooth(ob)


def grid(name, P, closed_u=False):
    """Quad grid from points P (rows, cols, 3); closed_u joins the last column to the first."""
    r, c, _ = P.shape
    faces = []
    cu = c if closed_u else c - 1
    for i in range(r - 1):
        for j in range(cu):
            a = i * c + j
            b = i * c + (j + 1) % c
            faces.append((a, b, b + c, a + c))
    return new_object(name, P.reshape(-1, 3), faces)


def face_outward(ob, centre):
    """Flip all faces if they point towards `centre` on average."""
    me = ob.data
    n = len(me.polygons)
    c = np.zeros(n * 3, np.float32)
    me.polygons.foreach_get("center", c)
    nn = np.zeros(n * 3, np.float32)
    me.polygons.foreach_get("normal", nn)
    if np.sum((c.reshape(-1, 3) - np.asarray(centre, np.float32)) * nn.reshape(-1, 3)) < 0:
        me.flip_normals()
        me.update()


def join(obs, name):
    ob = cc.join(obs, name)
    ob.name = name
    return ob


# ====================================================================== UVs + shading
def write_uvs(cx, ob):
    """Per-face cylindrical UVs in fabric tiles: torso around the vertical axis, sleeves around the arm, legs around each leg."""
    me = ob.data
    L = cx.L
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    uv = me.uv_layers.new(name="UVMap")
    co = cc.vcoords(ob).astype(np.float64)
    hipz = float(L["hip"][2])
    armz, army = float(L["shoulder"][2]), float(L["shoulder"][1])
    legx = abs(float(L["knee"][0]))
    legs = bool(ob.get("wr_legs", False))
    out = np.zeros((len(me.loops), 2), np.float32)
    for p in me.polygons:
        c = np.array(p.center)
        vs = co[list(p.vertices)]
        torso = False
        if abs(c[0]) > cx.sx + 0.035 * cx.k and abs(c[2] - armz) < 0.2 * cx.k:
            ang = np.arctan2(vs[:, 2] - armz, vs[:, 1] - army)
            rad, v = 0.06, np.abs(vs[:, 0])
        elif legs and c[2] < hipz - 0.04 * cx.k:
            s = 1.0 if c[0] >= 0 else -1.0
            ang = np.arctan2(vs[:, 0] - s * legx, -(vs[:, 1] - float(L["knee"][1])))
            rad, v = 0.085, vs[:, 2]
        else:
            ang = np.arctan2(vs[:, 0], -(vs[:, 1] - cx.cy))
            rad, v = 0.17, vs[:, 2]
            torso = True
        ang = ang - ang[0]
        ang = (ang + np.pi) % (2 * np.pi) - np.pi
        a0 = np.arctan2(vs[0, 0], -(vs[0, 1] - cx.cy)) if torso else 0.0
        li = list(p.loop_indices)
        out[li, 0] = (ang + a0) * rad / TILE
        out[li, 1] = v / TILE
    uv.data.foreach_set("uv", out.reshape(-1))
    add_macro_uv(ob, out)


MACRO = 0.25        # UV2 = UV1 x 0.25: one macro tile (cloth_macro_*.png, soft colour patches and drape folds) = 0.8 m


def add_macro_uv(ob, uv1):
    me = ob.data
    uv2 = me.uv_layers.new(name="UVMacro")
    uv2.data.foreach_set("uv", (uv1 * MACRO).astype(np.float32).reshape(-1))


def paint(cx, ob, ao=0.32):
    """Soft painterly vertex shading: cavity darkening, lighter towards the top, shaded undersides."""
    from clothing import FIXED
    names = {m.name.split(".")[0] for m in ob.data.materials}
    cc.shade_colors(ob, fixed={k: v for k, v in FIXED.items() if k in names}, ao=ao, grad=(0.9, 1.0), zr=(0.0, cx.h))


# ====================================================================== weights
def skirt_weights(cx, ob, z_top, top_blend=0.07, leg_max=0.86, split=0.15, shin_max=0.34):
    """Hanging cloth below the waist: the waist ring follows the body (transferred weights), then hips, then mostly the
    thighs with a soft left/right split, and a little shin below the knee so a bent knee pushes the hem back."""
    L = cx.L
    co = cc.vcoords(ob)
    W = cc.get_weights(ob)
    n = len(co)
    for kn in ("Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"):
        W.setdefault(kn, np.zeros(n, np.float32))
    z = co[:, 2]
    hz, kz = float(L["hip"][2]), float(L["knee"][2])
    k = cx.k
    f = sm((z_top - z) / (top_blend * k))
    leg = leg_max * sm((hz + 0.04 * k - z) / (0.24 * k))
    shin = shin_max * sm((kz + 0.03 * k - z) / (0.16 * k))
    side = sm((co[:, 0] + split / 2 * k) / (split * k))
    A = {"Hips": 1 - leg, "LeftUpperLeg": leg * side * (1 - shin), "RightUpperLeg": leg * (1 - side) * (1 - shin),
         "LeftLowerLeg": leg * side * shin, "RightLowerLeg": leg * (1 - side) * shin}
    for kn in W:
        W[kn] = W[kn] * (1 - f) + A.get(kn, 0.0) * f
    cc.set_weights(ob, cx.arm, W)
    cc.tidy_weights(ob)


# ====================================================================== shared cuts
def neck_cut(cx, drop=0.03, dz=0.0, width=0.0):
    """Crew/scoop neckline: a tilted plane through the neck base, lower at the front. It sits on the shoulders and
    collarbones (identical on the old head and on the slimmer Eye&Face-kit neck), not on the neck column."""
    L, k = cx.L, cx.k
    co = np.array([0.0, L["neck"][1], L["neck"][2] + (0.006 + dz) * k])
    no = unit([0.0, -drop / 0.09, 1.0])
    r = (0.15 + width) * k
    return dict(co=co, no=no, within=lambda c: (c[0] ** 2 + (c[1] - co[1]) ** 2) < r * r and c[2] > co[2] - 0.12 * k,
                purge=lambda c: float((c - co) @ no) > 0 and abs(c[0]) < 0.14 * k and c[2] > co[2] - 0.11 * k)


def in_collar(cx, nc, w):
    ncn = unit(nc["no"])
    k = cx.k
    return lambda co: ((co - nc["co"]) @ ncn > -w - 1e-4) & ((co[:, 0] ** 2 + (co[:, 1] - nc["co"][1]) ** 2) < (0.17 * k) ** 2) \
        & (co[:, 2] > nc["co"][2] - 0.13 * k)


def sleeve_cut(cx, x):
    """Planes across both arms at distance x from the centre line, perpendicular to the arm."""
    L = cx.L
    out = []
    for s in (1, -1):
        if x > abs(L["elbow"][0]):
            d = unit(L["wrist"] - L["elbow"])
            base = np.array(L["elbow"], np.float64)
        else:
            d = unit(L["elbow"] - L["shoulder"])
            base = np.array(L["shoulder"], np.float64)
        co = base + d * ((x - abs(base[0])) / abs(d[0]))
        out.append(dict(co=co * np.array([s, 1, 1]), no=d * np.array([s, 1, 1]), within=(lambda c, s=s: c[0] * s > cx.sx * 0.5)))
    return out


# ====================================================================== garments
def top_sweater(cx):
    L, k = cx.L, cx.k
    hem = float(L["hips"][2]) - 0.035 * k
    wr = abs(float(L["wrist"][0])) - 0.012 * k
    nc = neck_cut(cx, drop=0.028)
    ncn = unit(nc["no"])
    rib_h, cuff_w, col_w = 0.05 * k, 0.05 * k, 0.024 * k
    cuts = [dict(co=(0, 0, hem), no=(0, 0, -1)), nc] + sleeve_cut(cx, wr)
    loops = [dict(co=(0, 0, hem + rib_h), no=(0, 0, -1), clear=False),
             dict(co=nc["co"] - ncn * col_w, no=ncn, clear=False, within=nc["within"])]
    for c in sleeve_cut(cx, wr - cuff_w):
        c["clear"] = False
        loops.append(c)
    ob = shell_from_body(cx, "Top", lambda c: c[2] > hem - 0.05 and c[2] < L["head"][2] and abs(c[0]) < wr + 0.06, cuts + loops)

    def tfun(co):
        x = np.abs(co[:, 0])
        t = np.full(len(co), 0.016 * k)
        t += 0.012 * k * np.exp(-((co[:, 2] - cx.waist_z) / (0.13 * k)) ** 2) * (x < cx.sx)
        t += 0.006 * k * sm((x - cx.sx) / (0.08 * k))
        t += 0.014 * k * sm((hem + 0.10 * k - co[:, 2]) / (0.10 * k)) * (x < cx.sx + 0.02)
        return t
    snaps = [((0, 0, hem), (0, 0, 1))] + [(c["co"], c["no"]) for c in sleeve_cut(cx, wr)] + [(nc["co"], nc["no"])]
    fit_off_body(cx, ob, tfun, iters=16, snaps=snaps)
    col = in_collar(cx, nc, col_w)
    in_rib = lambda co: co[:, 2] < hem + rib_h + 1e-4
    in_cuff = lambda co: np.abs(co[:, 0]) > wr - cuff_w - 1e-4
    raise_band(ob, lambda co: in_rib(co) | in_cuff(co), 0.0035 * k)
    raise_band(ob, col, 0.004 * k)
    set_mats(ob, lambda c: np.where((c[:, 2] < hem + rib_h) | (np.abs(c[:, 0]) > wr - cuff_w) | col(c), "secondary", "primary"))
    thicken(ob, 0.0045 * k, 0.0014 * k)
    cx.mask_box((-(wr - 0.035 * k), None, hem + 0.03 * k), (wr - 0.035 * k, None, None), extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    return [ob], dict(label="Cosy Sweater", colours={"primary": "Knit", "secondary": "Ribbing"},
                      fabric={"primary": "fabric_knit", "secondary": "fabric_knit_rib"})


def top_tee(cx):
    L, k = cx.L, cx.k
    hem = float(L["hips"][2]) - 0.01 * k
    sl = cx.sx + 0.15 * k
    nc = neck_cut(cx, drop=0.04)
    ncn = unit(nc["no"])
    cuts = [dict(co=(0, 0, hem), no=(0, 0, -1)), nc] + sleeve_cut(cx, sl)
    loops = [dict(co=nc["co"] - ncn * 0.016 * k, no=ncn, clear=False, within=nc["within"]),
             dict(co=(0, 0, hem + 0.018 * k), no=(0, 0, -1), clear=False)]
    for c in sleeve_cut(cx, sl - 0.022 * k):
        c["clear"] = False
        loops.append(c)
    ob = shell_from_body(cx, "Top", lambda c: c[2] > hem - 0.05 and c[2] < L["head"][2] and abs(c[0]) < sl + 0.06, cuts + loops)

    def tfun(co):
        x = np.abs(co[:, 0])
        t = np.full(len(co), 0.012 * k)
        t += 0.010 * k * np.exp(-((co[:, 2] - cx.waist_z) / (0.12 * k)) ** 2) * (x < cx.sx)
        t += 0.010 * k * sm((x - cx.sx) / (0.10 * k))
        t += 0.011 * k * sm((hem + 0.10 * k - co[:, 2]) / (0.10 * k)) * (x < cx.sx + 0.02)
        return t
    snaps = [((0, 0, hem), (0, 0, 1))] + [(c["co"], c["no"]) for c in sleeve_cut(cx, sl)] + [(nc["co"], nc["no"])]
    fit_off_body(cx, ob, tfun, iters=14, snaps=snaps)
    col = in_collar(cx, nc, 0.016 * k)
    in_trim = lambda co: col(co) | (np.abs(co[:, 0]) > sl - 0.022 * k - 1e-4) | (co[:, 2] < hem + 0.018 * k + 1e-4)
    raise_band(ob, in_trim, 0.002 * k)
    set_mats(ob, lambda c: np.where(col(c) | (np.abs(c[:, 0]) > sl - 0.022 * k), "secondary", "primary"))
    thicken(ob, 0.0035 * k, 0.0011 * k)
    cx.mask_box((-(sl - 0.03 * k), None, hem + 0.03 * k), (sl - 0.03 * k, None, None), extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    return [ob], dict(label="Linen Tee", colours={"primary": "Shirt", "secondary": "Trim"},
                      fabric={"primary": "fabric_cotton", "secondary": "fabric_cotton"})


def bot_trousers(cx, base=0.010, top=None):
    L, k = cx.L, cx.k
    top = top if top is not None else min(cx.waist_z - 0.02 * k, float(L["spine"][2]) + 0.07 * k)
    hem = float(L["ankle"][2]) + 0.085 * k
    band_h, turn = 0.035 * k, 0.04 * k
    cuts = [dict(co=(0, 0, hem), no=(0, 0, -1)), dict(co=(0, 0, top), no=(0, 0, 1))]
    loops = [dict(co=(0, 0, top - band_h), no=(0, 0, 1), clear=False), dict(co=(0, 0, hem + turn), no=(0, 0, -1), clear=False)]
    ob = shell_from_body(cx, "Bottom", lambda c: hem - 0.05 < c[2] < top + 0.05 and abs(c[0]) < cx.sx + 0.08, cuts + loops)
    kz = float(L["knee"][2])

    def tfun(co):
        z = co[:, 2]
        t = np.full(len(co), base * k)
        t += 0.008 * k * sm((kz + 0.15 * k - z) / (0.3 * k))
        t += 0.004 * k * np.exp(-((z - L["hip"][2]) / (0.1 * k)) ** 2)
        return t
    fit_off_body(cx, ob, tfun, iters=12, snaps=[((0, 0, hem), (0, 0, 1)), ((0, 0, top), (0, 0, 1))])
    raise_band(ob, lambda co: (co[:, 2] > top - band_h - 1e-4) | (co[:, 2] < hem + turn + 1e-4), 0.0028 * k)
    set_mats(ob, lambda c: np.where(c[:, 2] > top - band_h, "secondary", "primary"))
    ob["wr_legs"] = True
    thicken(ob, 0.004 * k, 0.0012 * k)
    cx.mask_box((None, None, hem + 0.035 * k), (None, None, top - 0.03 * k))
    return [ob], dict(label="Comfy Trousers", colours={"primary": "Trousers", "secondary": "Waistband"},
                      fabric={"primary": "fabric_corduroy", "secondary": "fabric_cotton"})


def smooth_ring(r, it=2):
    for _ in range(it):
        r = (np.roll(r, 1) + 2 * r + np.roll(r, -1)) / 4
    return r


def skirt_surface(cx, z_top, z_hem, n=72, rows=26, flare=(0.165, 0.185), wave=0.042, nwave=9, clear=0.012, extra=0.0, start=None):
    """A-line skirt: at every height the larger of (body envelope + clear) and an ellipse growing from the waist ring;
    soft wide folds that grow towards the hem. Returns points (rows, n, 3), angle 0 = front."""
    k = cx.k
    th = np.linspace(0, 2 * np.pi, n, endpoint=False)
    r0 = smooth_ring(cx.ring(z_top, clear * k, n), 3)
    a0 = float(np.mean([r0[n // 4], r0[3 * n // 4]]))
    b0 = float(np.mean([r0[0], r0[n // 2]]))
    ts = np.linspace(0, 1, rows) ** 0.9
    P = np.zeros((rows, n, 3))
    prev = r0
    for i, t in enumerate(ts):
        z = z_top + (z_hem - z_top) * t
        if start is not None:           # stay close to the body down to `start` (under a top's hem), flare below it
            t = float(np.clip((start - z) / (start - z_hem), 0, 1))
        a = a0 + flare[0] * k * (t ** 0.8)
        b = b0 + flare[1] * k * (t ** 0.8)
        ell = a * b / np.sqrt((b * np.sin(th)) ** 2 + (a * np.cos(th)) ** 2)
        tight = start is not None and t <= 0.0
        raw = cx.ring(z, (clear + 0.012 * t) * k, n)
        rb = smooth_ring(raw, 1 if tight else 3)
        if tight:                        # hugging zone under a top: follow the body exactly
            r = np.where(rb > 0.02, rb, prev)       # a ray that slips between the legs keeps the ring above
        else:
            base = r0 * (1 - sm(t / 0.25)) + ell * sm(t / 0.25)
            r = np.maximum(base, rb)
            r = np.maximum(r, prev - 0.004 * k)
            r = np.maximum(smooth_ring(r, 2), raw)      # smoothing must not cut into a thigh or hip
        prev = r
        fold = 1 + wave * (t ** 1.4) * (np.sin(th * nwave + 0.6) + 0.35 * np.sin(th * (2 * nwave + 1) + 1.9))
        r = r * fold + extra * k
        P[i, :, 0] = np.sin(th) * r
        P[i, :, 1] = cx.cy - np.cos(th) * r
        P[i, :, 2] = z
    return P, th


def make_apron(cx, wz, th, ap_bottom, clear=0.012, extra=0.0085, flare=(0.165, 0.185), wave=0.042, lift=0.016,
               band_clear=0.012, bib_clear=0.0205, strap_clear=0.025, bib_w=0.105, bib_top=0.035, half_ang=0.32 * np.pi,
               with_bow=True, role="secondary"):
    """Bib apron: waistband ring, front skirt panel (sector of an A-line surface), bib, cross-back straps, bow.
    Returns (band, panel, bib, [straps], bow or None, waist ring radii)."""
    L, k = cx.L, cx.k
    # ---- waistband (apron tie): a raised ring over the join
    wb_rows = np.array([0.026, 0.02, 0.0, -0.02, -0.026]) * k
    wb_out = np.array([0.008, 0.0155, 0.0175, 0.0155, 0.008]) * k
    rw = smooth_ring(cx.ring(wz, band_clear * k, 72), 3)
    WB = np.zeros((5, 72, 3))
    for i in range(5):
        rr = smooth_ring(cx.ring(wz + wb_rows[i], band_clear * k, 72), 3)
        rr = np.maximum(rr, rw - 0.004 * k) + wb_out[i]
        WB[i, :, 0] = np.sin(th) * rr
        WB[i, :, 1] = cx.cy - np.cos(th) * rr
        WB[i, :, 2] = wz + wb_rows[i]
    wb = grid("Band", WB, closed_u=True)
    face_outward(wb, (0, cx.cy, wz))
    one_mat(wb, role)

    # ---- apron skirt panel: a front sector of the skirt surface, 8 mm proud, rounded lower corners
    ap_bot = ap_bottom
    AP, _ = skirt_surface(cx, wz, ap_bot, clear=clear, extra=extra, flare=flare, wave=wave)
    # stand further off the skirt towards the hem (8 -> 24 mm): the two layers never cross when the legs split them
    for i in range(AP.shape[0]):
        v = i / (AP.shape[0] - 1)
        d = AP[i, :, :2] - np.array([0.0, cx.cy])
        AP[i, :, :2] += d / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-9) * lift * k * v ** 1.5
    n = AP.shape[1]
    half = half_ang
    cols = 25
    us = np.linspace(-1, 1, cols)
    rows = AP.shape[0]
    A = np.zeros((rows, cols, 3))
    for i in range(rows):
        v = i / (rows - 1)
        wfac = (0.62 + 0.38 * sm(v / 0.22)) * (1 - 0.30 * sm((v - 0.80) / 0.20) ** 2)
        idx = ((us * half * wfac) % (2 * np.pi)) / (2 * np.pi) * n
        i0 = np.floor(idx).astype(int) % n
        f = (idx - np.floor(idx))[:, None]
        A[i] = AP[i, i0] * (1 - f) + AP[i, (i0 + 1) % n] * f
    A[:, :, 2] += (np.abs(us)[None, :] ** 3) * sm((np.linspace(0, 1, rows)[:, None] - 0.75) / 0.25) * 0.03 * k
    apron = grid("ApronSkirt", A)
    face_outward(apron, (0, cx.cy, (wz + ap_bot) / 2))
    one_mat(apron, role)
    thicken(apron, 0.004 * k, 0.0013 * k)

    # ---- bib: front patch on the bodice, rounded top
    zb0, zb1 = wz + 0.012 * k, float(L["upper_chest"][2]) + bib_top * k
    rows_b, cols_b = 14, 13
    B = np.zeros((rows_b, cols_b, 3))
    for i in range(rows_b):
        v = i / (rows_b - 1)
        z = zb0 + (zb1 - zb0) * v
        hw = (bib_w - 0.03 * v) * k * (1 - 0.18 * sm((v - 0.8) / 0.2) ** 2)
        for j in range(cols_b):
            x = hw * (j / (cols_b - 1) * 2 - 1)
            B[i, j] = (x, cx.front_y(x, z, bib_clear * k), z)
    for _ in range(3):      # bridge the chest instead of shrink-wrapping it
        B[1:-1, :, 1] = np.minimum(B[1:-1, :, 1], (B[:-2, :, 1] + B[2:, :, 1]) / 2)
        B[:, 1:-1, 1] = np.minimum(B[:, 1:-1, 1], (B[:, :-2, 1] + B[:, 2:, 1]) / 2)
    bib = grid("Bib", B)
    face_outward(bib, (0, cx.cy, (zb0 + zb1) / 2))
    one_mat(bib, role)
    thicken(bib, 0.004 * k, 0.0013 * k)

    # ---- straps: from the bib's top corners over the shoulders down to the back of the waistband
    straps = []
    xs_top = (bib_w - 0.03) * k * 0.82
    zc = float(L["chest"][2]) + 0.03 * k
    for s in (1, -1):
        segs = 30
        pts = []
        a0 = math.atan2(zb1 - 0.012 * k - zc, 0.2)
        a1 = math.pi - math.atan2(wz + 0.01 * k - zc, 0.2)
        for q in range(segs + 1):
            f = q / segs
            a = a0 + (a1 - a0) * f
            x = s * (xs_top * 0.9 + 0.062 * k * sm(f / 0.3) * (1 - sm((f - 0.5) / 0.5)) - sm((f - 0.5) / 0.5) * 0.012 * k)
            d = np.array([0.0, -math.cos(a), math.sin(a)])
            rs = np.linspace(0.34 * k, 0.0, 120)
            Pp = np.array([x, cx.cy, zc])[None, :] + rs[:, None] * d[None, :]
            dd = cx.sdf(Pp.astype(np.float32)) - strap_clear * k
            j = int(np.argmax(dd < 0))
            r = rs[j - 1] + (rs[j] - rs[j - 1]) * (dd[j - 1] / (dd[j - 1] - dd[j] + 1e-9)) if j > 0 else rs[0]
            pts.append(np.array([x, cx.cy - math.cos(a) * r, zc + math.sin(a) * r]))
        pts = np.array(pts)
        for _ in range(4):
            pts[1:-1] = (pts[:-2] + 2 * pts[1:-1] + pts[2:]) / 4
        hwid = 0.016 * k
        st = grid("Strap", np.stack([pts + np.array([-hwid, 0, 0]), pts, pts + np.array([hwid, 0, 0])], 1))
        face_outward(st, (s * 0.05, cx.cy, zc))
        one_mat(st, role)
        thicken(st, 0.0035 * k, 0.001 * k)
        straps.append(st)

    bow = None
    if with_bow:
        # ---- bow at the back of the band
        yb = cx.cy + float(rw[len(rw) // 2]) + 0.03 * k
        bows = []

        def blob(loc, scale, roty):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=1.0, location=loc)
            o = bpy.context.active_object
            o.scale = scale
            o.rotation_euler = (0, math.radians(roty), 0)
            cc.select_only(o)
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
            one_mat(o, role)
            bows.append(o)
        for s in (1, -1):
            blob((s * 0.052 * k, yb, wz + 0.004 * k), (0.05 * k, 0.014 * k, 0.03 * k), -18 * s)
            blob((s * 0.03 * k, yb + 0.002 * k, wz - 0.07 * k), (0.02 * k, 0.008 * k, 0.07 * k), 14 * s)
        blob((0, yb + 0.004 * k, wz + 0.002 * k), (0.018 * k, 0.016 * k, 0.02 * k), 0)
        bow = join(bows, "Bow")
        cc.shade_smooth(bow)
    return wb, apron, bib, straps, bow, rw


def top_apron_dress(cx):
    L, k = cx.L, cx.k
    wz = cx.waist_z
    sl = cx.sx + 0.135 * k                     # short puff sleeve
    hem = float(L["knee"][2]) - 0.13 * k       # midi: below the knee
    nc = neck_cut(cx, drop=0.055, dz=-0.012, width=0.01)
    ncn = unit(nc["no"])
    # ---- bodice (from the body mesh)
    cuts = [dict(co=(0, 0, wz - 0.012 * k), no=(0, 0, -1)), nc] + sleeve_cut(cx, sl)
    loops = [dict(co=nc["co"] - ncn * 0.014 * k, no=ncn, clear=False, within=nc["within"])]
    for c in sleeve_cut(cx, sl - 0.028 * k):
        c["clear"] = False
        loops.append(c)
    bod = shell_from_body(cx, "Top", lambda c: c[2] > wz - 0.06 and c[2] < L["head"][2] and abs(c[0]) < sl + 0.06, cuts + loops)

    def tfun(co):
        x = np.abs(co[:, 0])
        t = np.full(len(co), 0.010 * k)
        puff = np.exp(-((x - (cx.sx + 0.065 * k)) / (0.05 * k)) ** 2)
        t += 0.026 * k * puff * (x > cx.sx - 0.02 * k)
        t += 0.004 * k * sm((wz + 0.06 * k - co[:, 2]) / (0.06 * k)) * (x < cx.sx)
        return t
    snaps = [((0, 0, wz - 0.012 * k), (0, 0, 1))] + [(c["co"], c["no"]) for c in sleeve_cut(cx, sl)] + [(nc["co"], nc["no"])]
    fit_off_body(cx, bod, tfun, iters=12, snaps=snaps)
    col = in_collar(cx, nc, 0.014 * k)
    in_cuff = lambda co: np.abs(co[:, 0]) > sl - 0.028 * k - 1e-4
    raise_band(bod, lambda co: col(co) | in_cuff(co), 0.003 * k)
    set_mats(bod, lambda c: np.where(col(c) | in_cuff(c), "secondary", "primary"))
    thicken(bod, 0.004 * k, 0.0012 * k)

    # ---- skirt (lofted), its top ring hidden under the waistband
    P, th = skirt_surface(cx, wz, hem, clear=0.012)
    sk = grid("Skirt", P, closed_u=True)
    P_dress = P
    face_outward(sk, (0, cx.cy, (wz + hem) / 2))
    one_mat(sk, "primary")
    thicken(sk, 0.005 * k, 0.0016 * k)

    wb, apron, bib, straps, bow, rw = make_apron(cx, wz, th, hem + 0.085 * k)

    # ---- weights
    for o in (sk, apron, wb, bib, bow, *straps):
        cc.transfer_weights(cx.body, o, cx.arm)
    skirt_weights(cx, sk, wz)
    skirt_weights(cx, apron, wz)
    add_cloth_chains(cx, "apron_dress", P_dress, th, wz - 0.06 * k, hem, [sk, apron])
    apr = join([apron, wb, bib, bow, *straps], "Apron")
    dress = join([bod, sk], "Top")
    cx.mask_box((-(sl - 0.035 * k), None, wz - 0.05 * k), (sl - 0.035 * k, None, None), extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    cx.mask_box((None, None, max(hem + 0.075 * k, float(L["knee"][2]) + 0.10 * k)), (None, None, wz + 0.02 * k))
    return [dress, apr], dict(label="Apron Dress", replaces=["bottom"], colours={"primary": "Dress", "secondary": "Apron"},
                              fabric={"primary": "fabric_cotton", "secondary": "fabric_linen"})


def top_blouse(cx):
    L, k = cx.L, cx.k
    hem = float(L["hips"][2]) + 0.005 * k
    sl = cx.sx + 0.16 * k
    nc = neck_cut(cx, drop=0.05, dz=-0.008, width=0.01)
    ncn = unit(nc["no"])
    cuts = [dict(co=(0, 0, hem), no=(0, 0, -1)), nc] + sleeve_cut(cx, sl)
    loops = [dict(co=nc["co"] - ncn * 0.014 * k, no=ncn, clear=False, within=nc["within"]),
             dict(co=(0, 0, hem + 0.02 * k), no=(0, 0, -1), clear=False)]
    for c in sleeve_cut(cx, sl - 0.03 * k):
        c["clear"] = False
        loops.append(c)
    ob = shell_from_body(cx, "Top", lambda c: c[2] > hem - 0.05 and c[2] < L["head"][2] and abs(c[0]) < sl + 0.06, cuts + loops)

    def tfun(co):
        x = np.abs(co[:, 0])
        t = np.full(len(co), 0.011 * k)
        t += 0.030 * k * np.exp(-((x - (cx.sx + 0.08 * k)) / (0.055 * k)) ** 2) * (x > cx.sx - 0.02 * k)     # puff sleeve
        t += 0.008 * k * np.exp(-((co[:, 2] - cx.waist_z) / (0.10 * k)) ** 2) * (x < cx.sx)
        t += 0.012 * k * sm((hem + 0.10 * k - co[:, 2]) / (0.10 * k)) * (x < cx.sx + 0.02)
        return t
    snaps = [((0, 0, hem), (0, 0, 1))] + [(c["co"], c["no"]) for c in sleeve_cut(cx, sl)] + [(nc["co"], nc["no"])]
    fit_off_body(cx, ob, tfun, iters=13, snaps=snaps)
    col = in_collar(cx, nc, 0.014 * k)
    in_cuff = lambda co: np.abs(co[:, 0]) > sl - 0.03 * k - 1e-4
    raise_band(ob, lambda co: col(co) | in_cuff(co) | (co[:, 2] < hem + 0.02 * k + 1e-4), 0.0028 * k)
    set_mats(ob, lambda c: np.where(col(c) | in_cuff(c), "secondary", "primary"))
    thicken(ob, 0.0035 * k, 0.0011 * k)
    cx.mask_box((-(sl - 0.035 * k), None, hem + 0.03 * k), (sl - 0.035 * k, None, None), extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    return [ob], dict(label="Puff-Sleeve Blouse", colours={"primary": "Blouse", "secondary": "Trim"},
                      fabric={"primary": "fabric_linen", "secondary": "fabric_cotton"})


def bot_shorts(cx):
    L, k = cx.L, cx.k
    top = min(cx.waist_z - 0.02 * k, float(L["spine"][2]) + 0.07 * k)
    hem = float(L["hip"][2]) - 0.21 * k
    band_h, turn = 0.035 * k, 0.035 * k
    cuts = [dict(co=(0, 0, hem), no=(0, 0, -1)), dict(co=(0, 0, top), no=(0, 0, 1))]
    loops = [dict(co=(0, 0, top - band_h), no=(0, 0, 1), clear=False), dict(co=(0, 0, hem + turn), no=(0, 0, -1), clear=False)]
    ob = shell_from_body(cx, "Bottom", lambda c: hem - 0.05 < c[2] < top + 0.05 and abs(c[0]) < cx.sx + 0.08, cuts + loops)
    fit_off_body(cx, ob, lambda co: 0.010 * k + 0.007 * k * sm((L["hip"][2] - co[:, 2]) / (0.2 * k)), iters=12,
                 snaps=[((0, 0, hem), (0, 0, 1)), ((0, 0, top), (0, 0, 1))])
    in_turn = lambda co: co[:, 2] < hem + turn + 1e-4
    raise_band(ob, lambda co: (co[:, 2] > top - band_h - 1e-4) | in_turn(co), 0.003 * k)
    set_mats(ob, lambda c: np.where((c[:, 2] > top - band_h) | (c[:, 2] < hem + turn), "secondary", "primary"))
    ob["wr_legs"] = True
    thicken(ob, 0.004 * k, 0.0012 * k)
    cx.mask_box((None, None, hem + 0.035 * k), (None, None, top - 0.03 * k))
    return [ob], dict(label="Turn-up Shorts", colours={"primary": "Shorts", "secondary": "Turn-ups"},
                      fabric={"primary": "fabric_canvas", "secondary": "fabric_canvas"})


def _skirt_bottom(cx, hem, flare, wave, nwave, tier=None):
    L, k = cx.L, cx.k
    top = cx.waist_z
    n, rows = 72, 24
    P, th = skirt_surface(cx, top, hem, n=n, rows=rows, flare=flare, wave=wave, nwave=nwave, clear=0.004,
                          start=float(L["hips"][2]) - 0.055 * k)
    sk = grid("Bottom", P, closed_u=True)
    face_outward(sk, (0, cx.cy, (top + hem) / 2))
    me = sk.data
    me.materials.append(cc.material("primary"))
    me.materials.append(cc.material("secondary"))
    band_rows = 2
    idx = np.array([1 if (i // n) < band_rows or (tier is not None and (i // n) >= rows - 1 - tier) else 0
                    for i in range(len(me.polygons))], np.int32)
    me.polygons.foreach_set("material_index", idx)
    thicken(sk, 0.004 * k, 0.0014 * k)
    cc.transfer_weights(cx.body, sk, cx.arm)
    skirt_weights(cx, sk, top)
    add_cloth_chains(cx, getattr(cx, "pid", "skirt"), P, th, float(L["hips"][2]) - 0.055 * k, hem, [sk])
    # knee-length: keep the knees (seen when sitting); maxi: the shins are under cloth, hide them down to a hand above the hem
    long = hem < float(L["knee"][2]) - 0.2 * k
    cx.mask_box((None, None, hem + 0.075 * k if long else max(hem + 0.075 * k, float(L["knee"][2]) + 0.10 * k)), (None, None, top - 0.03 * k))
    return sk


def bot_skirt(cx):
    sk = _skirt_bottom(cx, float(cx.L["knee"][2]) + 0.03 * cx.k, (0.15, 0.17), 0.05, 10)
    return [sk], dict(label="Twirl Skirt", colours={"primary": "Skirt", "secondary": "Waistband"},
                      fabric={"primary": "fabric_cotton", "secondary": "fabric_cotton"})


def bot_long_skirt(cx):
    sk = _skirt_bottom(cx, float(cx.L["ankle"][2]) + 0.14 * cx.k, (0.17, 0.19), 0.04, 9, tier=2)
    return [sk], dict(label="Meadow Maxi Skirt", colours={"primary": "Skirt", "secondary": "Band & hem"},
                      fabric={"primary": "fabric_linen", "secondary": "fabric_linen"})


# ====================================================================== more tops / bottoms (creator regrowth)
def _tee_shell(cx, name, hem, sl, drop=0.04, loose=1.0, col_w=0.016, cuff_w=0.022, trims=True, extra_t=0.0):
    """Short- or long-sleeved fitted shell with a crew/scoop neck (rest-space trim bands). Returns (ob, collar pred, neck cut)."""
    L, k = cx.L, cx.k
    nc = neck_cut(cx, drop=drop)
    ncn = unit(nc["no"])
    cuts = [dict(co=(0, 0, hem), no=(0, 0, -1)), nc] + sleeve_cut(cx, sl)
    loops = [dict(co=nc["co"] - ncn * col_w * k, no=ncn, clear=False, within=nc["within"]),
             dict(co=(0, 0, hem + 0.02 * k), no=(0, 0, -1), clear=False)]
    for c in sleeve_cut(cx, sl - cuff_w * k):
        c["clear"] = False
        loops.append(c)
    ob = shell_from_body(cx, name, lambda c: c[2] > hem - 0.05 and c[2] < L["head"][2] and abs(c[0]) < sl + 0.06, cuts + loops)

    def tfun(co):
        x = np.abs(co[:, 0])
        t = np.full(len(co), (0.012 + extra_t) * k)
        t += 0.010 * k * loose * np.exp(-((co[:, 2] - cx.waist_z) / (0.12 * k)) ** 2) * (x < cx.sx)
        t += 0.008 * k * sm((x - cx.sx) / (0.10 * k))
        t += 0.016 * k * sm((hem + 0.10 * k - co[:, 2]) / (0.10 * k)) * (x < cx.sx + 0.02)
        return t
    snaps = [((0, 0, hem), (0, 0, 1))] + [(c["co"], c["no"]) for c in sleeve_cut(cx, sl)] + [(nc["co"], nc["no"])]
    fit_off_body(cx, ob, tfun, iters=14, snaps=snaps)
    col = in_collar(cx, nc, col_w * k)
    if trims:
        raise_band(ob, lambda co: col(co) | (np.abs(co[:, 0]) > sl - cuff_w * k - 1e-4) | (co[:, 2] < hem + 0.02 * k + 1e-4), 0.0022 * k)
    return ob, col, nc


def top_work_apron(cx):
    """Smith's / gardener's work outfit: rolled-sleeve shirt + long leather bib apron with cross-back straps (worn over bottoms)."""
    L, k = cx.L, cx.k
    hem = float(L["hips"][2]) - 0.01 * k
    sl = cx.sx + 0.20 * k
    ob, col, nc = _tee_shell(cx, "Top", hem, sl, drop=0.045, cuff_w=0.035)
    set_mats(ob, lambda c: np.full(len(c), "primary", dtype=object))
    thicken(ob, 0.0035 * k, 0.0011 * k)
    wz = cx.waist_z
    n = 72
    th = np.linspace(0, 2 * np.pi, n, endpoint=False)
    wb, apron, bib, straps, bow, rw = make_apron(cx, wz, th, float(L["knee"][2]) - 0.02 * k, clear=0.058, extra=0.006,
                                                 flare=(0.10, 0.13), wave=0.012, lift=0.012, band_clear=0.03, bib_clear=0.031,
                                                 strap_clear=0.03, bib_w=0.115, bib_top=0.06, half_ang=0.36 * np.pi, with_bow=False)
    for o in (apron, wb, bib, *straps):
        cc.transfer_weights(cx.body, o, cx.arm)
    skirt_weights(cx, apron, wz)
    P_ch, th_ch = skirt_surface(cx, wz, float(L["knee"][2]) - 0.02 * k, clear=0.058, flare=(0.10, 0.13), wave=0.012)
    add_cloth_chains(cx, "work_apron", P_ch, th_ch, wz - 0.05 * k, float(L["knee"][2]) - 0.02 * k, [apron], share_max=0.95, ramp=0.35, n_chains=24)
    apr = join([apron, wb, bib, *straps], "Apron")
    # cover zone, upper apron only: there the apron barely swings (near its waist pivot), so hiding the trouser front behind it
    # never opens a visible hole, and the thigh can no longer push trouser cloth through the apron at full stride.
    # (Down to the knee it opened holes when the apron swung aside.) The lower apron hangs on pushed sway chains.
    cx.cover = [[plane((0, cx.cy - 0.03 * k, 0), (0, 1, 0)), (0, 0, -1, float(L["knee"][2]) + 0.10 * k), (0, 0, 1, -(wz - 0.06 * k)),
                 (1, 0, 0, -0.095 * k), (-1, 0, 0, -0.095 * k)]]
    ncn = unit(nc["no"])
    cx.mask_box((-(sl - 0.03 * k), None, hem + 0.03 * k), (sl - 0.03 * k, None, None), extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    return [ob, apr], dict(label="Work Apron", colours={"primary": "Shirt", "secondary": "Apron"},
                           fabric={"primary": "fabric_cotton", "secondary": "leather"})


def top_cardigan(cx):
    """Open-front knitted cardigan (long sleeves, ribbed cuffs and hem, buttons) over a scoop-neck under-top."""
    L, k = cx.L, cx.k
    hem = float(L["hips"][2]) - 0.05 * k
    wr = abs(float(L["wrist"][0])) - 0.012 * k
    under, ucol, unc = _tee_shell(cx, "Under", float(L["hips"][2]) - 0.01 * k, cx.sx + 0.025 * k, drop=0.06, trims=False)
    set_mats(under, lambda c: np.full(len(c), "secondary", dtype=object))
    thicken(under, 0.003 * k, 0.001 * k)
    nc = neck_cut(cx, drop=0.02, dz=0.004, width=0.01)
    ncn = unit(nc["no"])
    zv = float(L["chest"][2]) + 0.03 * k                     # V opening reaches its widest at the collar, closes at zv
    wv0, wv1 = 0.012 * k, 0.07 * k
    cuts = [dict(co=(0, 0, hem), no=(0, 0, -1)), nc] + sleeve_cut(cx, wr)
    for sgn in (1, -1):
        # remove the front strip |x| < w(z) (w grows from wv0 at the hem to wv1 at the neck): one plane per side
        slope = (wv1 - wv0) / (nc["co"][2] - hem)
        co = np.array([sgn * wv0, 0.0, hem])
        no = unit([-sgn, 0.0, slope])
        cuts.append(dict(co=co, no=no, within=(lambda c, sgn=sgn: c[1] < cx.cy and c[0] * sgn >= -1e-4)))
    rib, cuff_w = 0.045 * k, 0.05 * k
    loops = [dict(co=(0, 0, hem + rib), no=(0, 0, -1), clear=False)]
    for c in sleeve_cut(cx, wr - cuff_w):
        c["clear"] = False
        loops.append(c)
    ob = shell_from_body(cx, "Top", lambda c: c[2] > hem - 0.05 and c[2] < L["head"][2] and abs(c[0]) < wr + 0.06, cuts + loops)

    def tfun(co):
        x = np.abs(co[:, 0])
        t = np.full(len(co), 0.024 * k)
        t += 0.010 * k * np.exp(-((co[:, 2] - cx.waist_z) / (0.13 * k)) ** 2) * (x < cx.sx)
        t += 0.008 * k * sm((x - cx.sx) / (0.08 * k))
        return t
    snaps = [((0, 0, hem), (0, 0, 1))] + [(c["co"], c["no"]) for c in sleeve_cut(cx, wr)] + [(nc["co"], nc["no"])]
    fit_off_body(cx, ob, tfun, iters=16, snaps=snaps)
    band = lambda co: (co[:, 2] < hem + rib + 1e-4) | (np.abs(co[:, 0]) > wr - cuff_w - 1e-4)
    placket = lambda co: (co[:, 1] < cx.cy) & (np.abs(co[:, 0]) < wv0 + (wv1 - wv0) * np.clip((co[:, 2] - hem) / (nc["co"][2] - hem), 0, 1) + 0.022 * k) \
        | (((co - nc["co"]) @ ncn) > -0.02 * k) & (co[:, 2] > nc["co"][2] - 0.12 * k) & ((co[:, 0] ** 2 + (co[:, 1] - nc["co"][1]) ** 2) < (0.17 * k) ** 2)
    raise_band(ob, lambda co: band(co) | placket(co), 0.003 * k)
    set_mats(ob, lambda c: np.full(len(c), "primary", dtype=object))
    thicken(ob, 0.005 * k, 0.0016 * k)
    btn = []
    for z in np.linspace(hem + 0.06 * k, zv - 0.02 * k, 4):
        w = wv0 + (wv1 - wv0) * (z - hem) / (nc["co"][2] - hem) + 0.012 * k
        y = cx.front_y(w, z, 0.031 * k)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.0085 * k, location=(w, y - 0.002 * k, z))
        o = bpy.context.active_object
        o.scale = (1, 0.5, 1)
        cc.select_only(o)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        one_mat(o, "fixed_wood")
        btn.append(o)
    for o in btn:
        cc.transfer_weights(cx.body, o, cx.arm)          # buttons follow the chest (unweighted verts export as "neutral_bone")
    top = join([ob] + btn, "Top")
    cx.mask_box((-(wr - 0.035 * k), None, hem + 0.03 * k), (wr - 0.035 * k, None, None), extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    return [top, under], dict(label="Snug Cardigan", colours={"primary": "Cardigan", "secondary": "Under-top"},
                              fabric={"primary": "fabric_knit", "secondary": "fabric_cotton"})


def top_tunic(cx):
    """Long-sleeved tunic with a slit V neck, flaring to mid-thigh, leather belt with a buckle (worn over bottoms)."""
    L, k = cx.L, cx.k
    hz = float(L["hips"][2])
    wr = abs(float(L["wrist"][0])) - 0.012 * k
    ob, col, nc = _tee_shell(cx, "Top", hz - 0.005 * k, wr, drop=0.07, cuff_w=0.04, extra_t=0.002)
    set_mats(ob, lambda c: np.where(col(c) | (np.abs(c[:, 0]) > wr - 0.04 * k), "secondary", "primary"))
    thicken(ob, 0.004 * k, 0.0012 * k)
    top_z = hz + 0.02 * k
    P, th = skirt_surface(cx, top_z, float(L["hip"][2]) - 0.19 * k, rows=14, flare=(0.10, 0.11), wave=0.03, nwave=8, clear=0.044)
    fl = grid("Flare", P, closed_u=True)
    face_outward(fl, (0, cx.cy, top_z - 0.1))
    one_mat(fl, "primary")
    thicken(fl, 0.004 * k, 0.0013 * k)
    wz = cx.waist_z
    rows = np.array([0.022, 0.018, 0.0, -0.018, -0.022]) * k
    outs = np.array([0.012, 0.019, 0.021, 0.019, 0.012]) * k
    rw = smooth_ring(cx.ring(wz, 0.014 * k, 72), 3)
    thb = np.linspace(0, 2 * np.pi, 72, endpoint=False)
    B = np.zeros((5, 72, 3))
    for i in range(5):
        rr = np.maximum(smooth_ring(cx.ring(wz + rows[i], 0.014 * k, 72), 3), rw - 0.004 * k) + outs[i]
        B[i, :, 0] = np.sin(thb) * rr
        B[i, :, 1] = cx.cy - np.cos(thb) * rr
        B[i, :, 2] = wz + rows[i]
    belt = grid("Belt", B, closed_u=True)
    face_outward(belt, (0, cx.cy, wz))
    one_mat(belt, "secondary")
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, cx.cy - float(rw[0]) - 0.024 * k, wz))
    bk = bpy.context.active_object
    bk.scale = (0.034 * k, 0.006 * k, 0.03 * k)
    cc.select_only(bk)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bv = bk.modifiers.new("b", "BEVEL")
    bv.width = 0.002 * k
    bv.segments = 2
    cc.apply_mods(bk)
    one_mat(bk, "fixed_brass")
    for o in (fl, belt, bk):
        cc.transfer_weights(cx.body, o, cx.arm)
    skirt_weights(cx, fl, top_z, top_blend=0.05)
    add_cloth_chains(cx, "tunic", P, th, top_z, float(L["hip"][2]) - 0.19 * k, [fl], share_max=0.5)
    top = join([ob, fl, belt, bk], "Top")
    ncn = unit(nc["no"])
    cx.mask_box((-(wr - 0.035 * k), None, hz + 0.0 * k), (wr - 0.035 * k, None, None), extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    return [top], dict(label="Adventurer Tunic", colours={"primary": "Tunic", "secondary": "Belt & cuffs"},
                       fabric={"primary": "fabric_linen", "secondary": "leather"})


def top_overalls(cx):
    """Denim dungarees (bib + straps + legs) over a short-sleeved shirt; one-piece (replaces the bottoms)."""
    L, k = cx.L, cx.k
    shirt, col, nc = _tee_shell(cx, "Shirt", float(L["hips"][2]) - 0.0 * k, cx.sx + 0.15 * k, drop=0.04)
    set_mats(shirt, lambda c: np.full(len(c), "secondary", dtype=object))
    thicken(shirt, 0.0035 * k, 0.0011 * k)
    top = min(cx.waist_z + 0.01 * k, float(L["spine"][2]) + 0.09 * k)
    hem = float(L["ankle"][2]) + 0.085 * k
    mask_before = list(cx.mask)
    legs_obs, _m = bot_trousers(cx, base=0.018, top=top)
    cx.mask = mask_before
    legs = legs_obs[0]
    REST.pop(legs.name, None)
    one_mat(legs, "primary")
    n = 72
    th = np.linspace(0, 2 * np.pi, n, endpoint=False)
    wb, panel, bib, straps, bow, rw = make_apron(cx, top - 0.02 * k, th, top - 0.03 * k, clear=0.03, band_clear=0.03,
                                                 bib_clear=0.031, strap_clear=0.03, bib_w=0.11, bib_top=0.0, with_bow=False, role="primary")
    for o in (panel, wb):
        bpy.data.objects.remove(o, do_unlink=True)
    btns = []
    for sgn in (1, -1):
        x = sgn * 0.075 * k
        z = float(L["upper_chest"][2]) - 0.0 * k
        y = cx.front_y(x, z, 0.036 * k)
        bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.011 * k, depth=0.005 * k, location=(x, y, z), rotation=(math.pi / 2, 0, 0))
        o = bpy.context.active_object
        one_mat(o, "fixed_brass")
        btns.append(o)
    for o in (bib, *straps, *btns):
        cc.transfer_weights(cx.body, o, cx.arm)
    legs.name = "Legs"
    ov = join([legs, bib, *straps, *btns], "Bottom")
    ov["wr_legs"] = True
    ncn = unit(nc["no"])
    cx.mask_box((-(cx.sx + 0.12 * k), None, float(L["hips"][2]) + 0.03 * k), (cx.sx + 0.12 * k, None, None),
                extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    cx.mask_box((None, None, hem + 0.035 * k), (None, None, top - 0.02 * k))
    return [shirt, ov], dict(label="Farmer Overalls", replaces=["bottom"], colours={"primary": "Denim", "secondary": "Shirt"},
                             fabric={"primary": "fabric_denim", "secondary": "fabric_cotton"})


def bot_work_trousers(cx):
    """Sturdy denim work trousers with leather knee patches and turn-ups."""
    L, k = cx.L, cx.k
    obs, meta = bot_trousers(cx)
    ob = obs[0]
    kz, ky, kx = float(L["knee"][2]), float(L["knee"][1]), abs(float(L["knee"][0]))
    top = min(cx.waist_z - 0.02 * k, float(L["spine"][2]) + 0.07 * k)
    patch = lambda c: (np.abs(c[:, 2] - (kz + 0.01 * k)) < 0.055 * k) & (np.abs(np.abs(c[:, 0]) - kx) < 0.045 * k) & (c[:, 1] < ky - 0.02 * k)
    band = lambda c: c[:, 2] > top - 0.035 * k
    REST.pop(ob.name, None)
    set_mats(ob, lambda c: np.where(patch(c) | band(c), "secondary", "primary"))
    meta.update(label="Patched Work Trousers", colours={"primary": "Trousers", "secondary": "Patches & band"},
                fabric={"primary": "fabric_denim", "secondary": "leather"})
    return [ob], meta


def shoe_wellies(cx):
    """Tall rubber boots: shell of the foot and shin up to below the knee, flat thick sole, rolled cuff."""
    L, k = cx.L, cx.k
    top = float(L["knee"][2]) - 0.085 * k
    cuff = 0.04 * k
    cuts = [dict(co=(0, 0, top), no=(0, 0, 1))]
    loops = [dict(co=(0, 0, top - cuff), no=(0, 0, 1), clear=False)]
    ob = shell_from_body(cx, "Shoes", lambda c: c[2] < top + 0.05, cuts + loops)
    az = float(L["ankle"][2])

    def tfun(co):
        z = co[:, 2]
        return 0.014 * k + 0.024 * k * sm((z - az) / (0.10 * k)) + 0.006 * k * sm((az + 0.02 * k - z) / (0.05 * k))
    fit_off_body(cx, ob, tfun, iters=10, snaps=[((0, 0, top), (0, 0, 1))])
    co = cc.vcoords(ob)
    co[:, 2] = np.maximum(co[:, 2], 0.0)            # flat sole on the ground plane
    cc.set_vcoords(ob, co)
    raise_band(ob, lambda c: c[:, 2] > top - cuff - 1e-4, 0.005 * k)
    set_mats(ob, lambda c: np.where((c[:, 2] > top - cuff) | (c[:, 2] < 0.012 * k), "secondary", "primary"))
    thicken(ob, 0.006 * k, 0.002 * k)
    cx.mask_box((None, None, None), (None, None, top - 0.03 * k))
    return [ob], dict(label="Puddle Wellies", colours={"primary": "Rubber", "secondary": "Trim & sole"},
                      fabric={"primary": "fabric_felt", "secondary": "fabric_felt"})


# ====================================================================== regrowth 2: vest, raincoat, cloak, bloomers
def _open_front_shell(cx, name, hem, sl, t_base, wv0, wv1, drop=0.02, rib=0.0, cuff_w=0.0, purge_v=True):
    """Shell with an open front (strip |x| < w(z), w from wv0 at the hem to wv1 at the neck) and sleeves cut at sl.
    Returns (ob, neck cut). Trim band predicates are the caller's (rest space)."""
    L, k = cx.L, cx.k
    nc = neck_cut(cx, drop=drop, dz=0.004, width=0.01)
    cuts = [dict(co=(0, 0, hem), no=(0, 0, -1)), nc] + sleeve_cut(cx, sl)
    for sgn in (1, -1):
        slope = (wv1 - wv0) / (nc["co"][2] - hem)
        cuts.append(dict(co=np.array([sgn * wv0, 0.0, hem]), no=unit([-sgn, 0.0, slope]),
                         within=(lambda c, sgn=sgn: c[1] < cx.cy and c[0] * sgn >= -1e-4)))
    loops = []
    if rib > 0:
        loops.append(dict(co=(0, 0, hem + rib), no=(0, 0, -1), clear=False))
    if cuff_w > 0:
        for c in sleeve_cut(cx, sl - cuff_w):
            c["clear"] = False
            loops.append(c)
    ob = shell_from_body(cx, name, lambda c: c[2] > hem - 0.05 and c[2] < L["head"][2] and abs(c[0]) < sl + 0.06, cuts + loops)

    def tfun(co):
        x = np.abs(co[:, 0])
        t = np.full(len(co), t_base * k)
        t += 0.008 * k * np.exp(-((co[:, 2] - cx.waist_z) / (0.13 * k)) ** 2) * (x < cx.sx)
        t += 0.006 * k * sm((x - cx.sx) / (0.08 * k))
        return t
    snaps = [((0, 0, hem), (0, 0, 1))] + [(c["co"], c["no"]) for c in sleeve_cut(cx, sl)] + [(nc["co"], nc["no"])]
    fit_off_body(cx, ob, tfun, iters=16, snaps=snaps)
    return ob, nc


def _front_buttons(cx, hem, z_top, nc, wv0, wv1, role, n=4, r=0.0085, clear=0.031, side=1.0):
    L, k = cx.L, cx.k
    out = []
    for z in np.linspace(hem + 0.05 * k, z_top, n):
        w = side * (wv0 + (wv1 - wv0) * (z - hem) / (nc["co"][2] - hem) + 0.012 * k)
        y = cx.front_y(w, z, clear * k)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=r * k, location=(w, y - 0.002 * k, z))
        o = bpy.context.active_object
        o.scale = (1, 0.5, 1)
        cc.select_only(o)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        one_mat(o, role)
        cc.transfer_weights(cx.body, o, cx.arm)
        out.append(o)
    return out


def top_vest_shirt(cx):
    """Rolled-sleeve shirt under a buttoned waistcoat with a deep V neck (worn over bottoms)."""
    L, k = cx.L, cx.k
    sl = abs(float(L["elbow"][0])) + 0.03 * k
    shirt, scol, snc = _tee_shell(cx, "Shirt", float(L["hips"][2]) - 0.01 * k, sl, drop=0.05, cuff_w=0.04)
    set_mats(shirt, lambda c: np.full(len(c), "secondary", dtype=object))
    thicken(shirt, 0.0035 * k, 0.0011 * k)
    hem = float(L["hips"][2]) - 0.02 * k
    wv0, wv1 = 0.004 * k, 0.085 * k
    vest, nc = _open_front_shell(cx, "Top", hem, cx.sx - 0.01 * k, 0.024, wv0, wv1, drop=0.01)
    set_mats(vest, lambda c: np.full(len(c), "primary", dtype=object))
    thicken(vest, 0.005 * k, 0.0016 * k)
    btn = _front_buttons(cx, hem, float(L["chest"][2]) - 0.02 * k, nc, wv0, wv1, "fixed_brass", n=4, r=0.008, clear=0.032)
    top = join([vest] + btn, "Top")
    ncn = unit(snc["no"])
    cx.mask_box((-(sl - 0.035 * k), None, float(L["hips"][2]) + 0.02 * k), (sl - 0.035 * k, None, None),
                extra=[plane(snc["co"] - ncn * 0.055 * k, ncn)])
    return [top, shirt], dict(label="Vest & Shirt", colours={"primary": "Vest", "secondary": "Shirt"},
                              fabric={"primary": "fabric_felt", "secondary": "fabric_cotton"})


def top_raincoat(cx):
    """Knee-length rain coat: long sleeves, stand collar, toggles down the front, flared skirt that sways (worn over bottoms)."""
    L, k = cx.L, cx.k
    wr = abs(float(L["wrist"][0])) - 0.01 * k
    hz = float(L["hips"][2])
    body, col, nc = _tee_shell(cx, "Top", hz - 0.005 * k, wr, drop=0.02, col_w=0.03, cuff_w=0.05, extra_t=0.012)
    set_mats(body, lambda c: np.where(col(c) | (np.abs(c[:, 0]) > wr - 0.05 * k), "secondary", "primary"))
    thicken(body, 0.005 * k, 0.0016 * k)
    top_z = hz + 0.02 * k
    hem = float(L["knee"][2]) - 0.02 * k
    P, th = skirt_surface(cx, top_z, hem, rows=18, flare=(0.10, 0.12), wave=0.025, nwave=7, clear=0.058)
    fl = grid("Skirt", P, closed_u=True)
    face_outward(fl, (0, cx.cy, (top_z + hem) / 2))
    one_mat(fl, "primary")
    thicken(fl, 0.005 * k, 0.0016 * k)
    cc.transfer_weights(cx.body, fl, cx.arm)
    skirt_weights(cx, fl, top_z, top_blend=0.05)
    add_cloth_chains(cx, "raincoat", P, th, top_z, hem, [fl], share_max=0.6, n_chains=16)
    tog = []
    for z in np.linspace(top_z + 0.05 * k, float(L["chest"][2]) + 0.04 * k, 4):      # on the bodice only: skirt toggles stretched between the legs
        surf = P if z < top_z else None
        y = cx.front_y(0.0, z, (0.07 if z < top_z else 0.036) * k) if surf is None else float(P[int(np.argmin(np.abs(P[:, 0, 2] - z))), 0, 1])
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.008 * k, depth=0.04 * k, location=(0, y - 0.006 * k, z),
                                            rotation=(0, math.pi / 2, 0))
        o = bpy.context.active_object
        one_mat(o, "secondary")
        cc.transfer_weights(cx.body, o, cx.arm)
        tog.append(o)
    coat = join([body, fl] + tog, "Top")
    ncn = unit(nc["no"])
    cx.mask_box((-(wr - 0.035 * k), None, hz + 0.0 * k), (wr - 0.035 * k, None, None), extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    return [coat], dict(label="Puddle Raincoat", colours={"primary": "Coat", "secondary": "Collar, cuffs & toggles"},
                        fabric={"primary": "fabric_canvas", "secondary": "leather"})


def _back_y(cx, x, z):
    """y of the body's back surface at (x, z) (largest y where the body is), scanning in from behind."""
    ys = np.linspace(0.45, cx.cy, 180)
    P = np.stack([np.full_like(ys, x), ys, np.full_like(ys, z)], -1).astype(np.float32)
    d = cx.sdf(P)
    j = int(np.argmax(d < 0))
    return float(ys[j]) if j > 0 else float(cx.cy)


def _lined(ob, th, rim_lining=True):
    """Felt shell with a lining: inner face and turned edges are the secondary colour, the outside primary."""
    me = ob.data
    me.materials.clear()
    me.materials.append(cc.material("primary"))
    me.materials.append(cc.material("secondary"))
    me.polygons.foreach_set("material_index", np.zeros(len(me.polygons), np.int32))
    m = ob.modifiers.new("solid", "SOLIDIFY")
    m.thickness = th
    m.offset = 1.0
    m.use_rim = True
    m.use_even_offset = False
    m.material_offset = 1              # the solidified copy (the inner face here) is the lining
    m.material_offset_rim = 1 if rim_lining else 0     # the turned edge shows it too (or stays the outer colour)
    b = ob.modifiers.new("bevel", "BEVEL")
    b.width = th * 0.4
    b.segments = 2
    b.limit_method = "ANGLE"
    b.angle_limit = math.radians(55)
    cc.select_only(ob)
    for md in list(ob.modifiers):
        if md.type != "ARMATURE":
            bpy.ops.object.modifier_apply(modifier=md.name)
    cc.shade_smooth(ob)


def top_hooded_cloak(cx):
    """Long-sleeved shirt, a shoulder capelet with a clasp, a calf-length cape down the back that sways, and the hood lying down."""
    L, k = cx.L, cx.k
    wr = abs(float(L["wrist"][0])) - 0.012 * k
    shirt, scol, snc = _tee_shell(cx, "Shirt", float(L["hips"][2]) - 0.01 * k, wr, drop=0.04, cuff_w=0.035)
    # AD r90: pale shirt slivers came through the cloak at the shoulder line and upper chest. Under a closed cloak the
    # shirt body is never seen: keep only the sleeves and a strip down the front opening.
    import bmesh as _bmx
    _b = _bmx.new()
    _b.from_mesh(shirt.data)
    _dead = []
    for f_ in _b.faces:
        c_ = f_.calc_center_median()
        in_torso = abs(c_.x) < cx.sx - 0.005 * k
        in_v = c_.y < cx.cy and abs(c_.x) < 0.075 * k
        if in_torso and not in_v:
            _dead.append(f_)
    _bmx.ops.delete(_b, geom=_dead, context="FACES")
    _b.to_mesh(shirt.data)
    _b.free()
    set_mats(shirt, lambda c: np.full(len(c), "secondary", dtype=object))
    thicken(shirt, 0.0035 * k, 0.0011 * k)
    # AD r88: from the front the cloak read as a waistcoat. It is now a real cloak: one lofted body all the way round
    # that falls from the shoulders to the knee (calf at the back) in soft folds, wide enough at the sides to cover
    # the lowered arms, parting in a narrow V below a clasp at the collarbone; a rounded capelet over the shoulders
    # and upper arms; the hood with its lining down the back.
    zc_top = float(L["upper_chest"][2]) - 0.05 * k
    z_clasp = float(L["neck"][2]) - 0.035 * k                                 # the clasp sits at the collarbone

    def v_cuts(z_lo, w_lo):
        out = []
        for sgn in (1, -1):
            slope = (0.0 - w_lo) / (z_clasp - z_lo)
            out.append(dict(co=np.array([sgn * w_lo, 0.0, z_lo]), no=unit([-sgn, 0.0, slope]),
                            within=(lambda c, sgn=sgn: c[1] < cx.cy and c[0] * sgn >= -1e-4 and c[2] < z_clasp)))
        return out

    # capelet: round, over the shoulders - its hem follows a U curve (lowest across the chest, rising out over the
    # upper arms), cut by planes tangent to that curve and softened by the bevel
    zc = float(L["chest"][2]) - 0.065 * k                # AD r88: a deeper capelet, well over the top of the cloak body
    nc = neck_cut(cx, drop=0.0, dz=0.012)
    yc0 = float(cx.cy)
    # AD r86: no spiky shoulder points - the capelet runs out over the upper arm (sleeve cut further out) and its hem
    # stops rising below the top of the arm, so it drapes over the arm like a capelet
    cuts = [nc] + sleeve_cut(cx, cx.sx + 0.17 * k) + v_cuts(zc - 0.01 * k, 0.012 * k)
    cu = 5.0 / k                                         # curvature of the hem: z = zc + cu * x^2 (the offset fit pulls it flatter)
    z_cap = float(L["shoulder"][2]) - 0.05 * k           # the hem never climbs above the upper arm (covers its top half)
    cuts.append(dict(co=np.array([0.0, yc0, zc]), no=np.array([0.0, 0.0, -1.0])))
    x_c = math.sqrt(max(z_cap - zc, 0.01) / cu)          # where the U hem reaches the arm line: level from there out
    for sg in (1, -1):
        cuts.append(dict(co=np.array([0.0, yc0, z_cap]), no=np.array([0.0, 0.0, -1.0]),
                         within=(lambda c, sg=sg: c[0] * sg > x_c)))
    for xi in [f * x_c / k for f in (0.25, 0.5, 0.75, 0.95)]:
        for sg in (1, -1):
            x_ = sg * xi * k
            cuts.append(dict(co=np.array([x_, yc0, zc + cu * x_ * x_]), no=unit([sg * 2 * cu * xi * k, 0.0, -1.0])))
    cap = shell_from_body(cx, "Mantle", lambda c: c[2] > zc - 0.08 and c[2] < L["head"][2] and abs(c[0]) < cx.sx + 0.2, cuts)
    fit_off_body(cx, cap, lambda co: np.full(len(co), 0.034 * k) + 0.008 * k * sm((np.abs(co[:, 0]) - cx.sx * 0.6) / (0.1 * k)),
                 iters=14, snaps=[(nc["co"], nc["no"])])
    _lined(cap, 0.006 * k, rim_lining=False)          # AD r90: no pale line along the capelet hem
    # cloak body: a loft all the way round, open at the front
    z_top = zc_top + 0.03 * k
    hem = float(L["knee"][2]) - 0.12 * k                  # back hem (calf); the fronts end at the knee
    hem_front = float(L["knee"][2]) - 0.01 * k
    rows, cols = 24, 61
    u_col = np.linspace(-1.0, 1.0, cols)
    front_w = np.abs(u_col) ** 2                          # 0 at the centre back, 1 at the front edges
    edge = sm((np.abs(u_col) - 0.9) / 0.1)                # the two front edge bands
    z_hem_c = hem + (hem_front - hem) * front_w
    ROWANG = np.zeros((rows, cols))
    LS, _ = skirt_surface(cx, cx.waist_z, float(L["ankle"][2]) + 0.14 * k, n=72, rows=24, flare=(0.17, 0.19), wave=0.04, nwave=9,
                          clear=0.004, start=float(L["hips"][2]) - 0.055 * k)
    TS, _ = skirt_surface(cx, cx.waist_z, float(L["knee"][2]) + 0.03 * k, n=72, rows=24, flare=(0.15, 0.17), wave=0.05, nwave=10,
                          clear=0.004, start=float(L["hips"][2]) - 0.055 * k)
    P = np.zeros((rows, cols, 3))
    prev = None
    side_x = cx.sx + 0.105 * k                            # the lowered arms hang inside the cloak
    for i in range(rows):
        t = i / (rows - 1)
        # the top edge rides up under the capelet at the front and back (no gap at the capelet hem), and stays below
        # the armpit at the sides (so it never meets the arm)
        x_top = np.abs(np.sin(np.pi + u_col * np.pi)) * cx.sx      # rough x of each column at the top edge
        z_top_c = np.minimum(zc + cu * x_top ** 2, z_cap) + 0.03 * k                      # 3 cm up under the capelet hem
        z_top_c = np.minimum(z_top_c, float(L["shoulder"][2]) - 0.10 * k)                # below the arm at the sides
        zc_row = z_top_c + (z_hem_c - z_top_c) * t        # per column (shorter at the front)
        # AD r90: a soft hem - it dips under each fold and lifts between them instead of one straight line
        zc_row = zc_row - 0.02 * k * t ** 3 * (0.5 + 0.5 * np.sin(u_col * np.pi * (np.pi - 0.1 * np.pi) / np.pi * 7.0 + 0.5 * np.pi))
        z = float(np.mean(zc_row))
        open_half = (0.035 + 0.07 * t) * np.pi           # the V opening below the clasp
        angs = np.pi + u_col * (np.pi - open_half)
        ROWANG[i] = angs
        cl = 0.045 + 0.035 * sm((float(L["hip"][2]) - z) / (0.25 * k))
        cl = 0.022 + (cl - 0.022) * sm(t / 0.22)          # the top tucks close under the capelet, then falls free
        ring = smooth_ring(cx.ring(z, cl * k, 96, rmax=0.3 * k + 0.05), 2)
        thr = np.linspace(0, 2 * np.pi, 96, endpoint=False)
        r = np.interp(angs % (2 * np.pi), thr, ring, period=2 * np.pi)
        for SK in (LS, TS):
            if SK[:, 0, 2].min() - 0.02 < z < SK[:, 0, 2].max():
                ii = int(np.argmin(np.abs(SK[:, 0, 2] - z)))
                rs = np.hypot(SK[ii, :, 0], SK[ii, :, 1] - cx.cy)
                ths = np.arctan2(SK[ii, :, 0], -(SK[ii, :, 1] - cx.cy)) % (2 * np.pi)
                o = np.argsort(ths)
                r = np.maximum(r, np.interp(angs % (2 * np.pi), ths[o], rs[o], period=2 * np.pi) + 0.035 * k)
        r = np.where(r > 0.02, r, prev if prev is not None else 0.15 * k)
        # falls from the shoulder line: at the sides it stays out past the hanging arms (eases in only at the very top)
        sa = np.abs(np.sin(angs))
        r = np.maximum(r, sm((sa - 0.55) / 0.35) * side_x / np.maximum(sa, 0.3) * (0.8 + 0.2 * sm(t / 0.2)))
        # soft folds all round, deeper toward the hem and on the fronts (AD r88: no flat front)
        amp = (0.006 + 0.02 * t ** 0.7) * k * (1.0 + 0.6 * front_w)
        r = r + 0.025 * k * t ** 0.8 + amp * np.sin((angs - np.pi) * 7.0 + 0.5 * np.pi)
        r = r - 0.01 * k * edge * (0.3 + 0.7 * t)        # the front edges roll in a little
        if prev is not None:
            r = np.maximum(r, prev - 0.003 * k)
        prev = r
        P[i, :, 0] = np.sin(angs) * r
        P[i, :, 1] = cx.cy - np.cos(angs) * r
        P[i, :, 2] = zc_row
    cape = grid("Top", P)
    face_outward(cape, (0, cx.cy, (z_top + hem) / 2))
    _lined(cape, 0.007 * k, rim_lining=False)          # AD r90: no pale rim where the top edge meets the capelet
    cc.transfer_weights(cx.body, cape, cx.arm)
    co = cc.vcoords(cape)
    W = cc.get_weights(cape)
    n = len(co)
    for kn in ("UpperChest", "Chest", "Spine", "Hips"):
        W.setdefault(kn, np.zeros(n, np.float32))
    for kn in W:
        W[kn][:] = 0
    tz = np.clip((z_top - co[:, 2]) / (z_top - float(L["hips"][2])), 0, 1)
    W["UpperChest"][:] = 1 - sm(tz / 0.5)
    W["Chest"][:] = sm(tz / 0.5) * (1 - sm((tz - 0.5) / 0.5))
    W["Spine"][:] = sm((tz - 0.5) / 0.5) * 0.6
    W["Hips"][:] = sm((tz - 0.5) / 0.5) * 0.4
    cc.set_weights(cape, cx.arm, W)
    cc.tidy_weights(cape)
    # AD r90: in a lunge or swing the leading thigh came through the front panels: below the hips the cloak follows
    # the legs a little (wide, soft split), like a long skirt. cloth_spring.gd _follow_params mirrors these numbers.
    skirt_weights(cx, cape, float(L["hips"][2]), leg_max=0.6, split=0.3, shin_max=0.2)
    Pfull = np.zeros((rows, 72, 3))
    th72 = np.linspace(0, 2 * np.pi, 72, endpoint=False)
    for i in range(rows):
        rr = np.hypot(P[i, :, 0], P[i, :, 1] - cx.cy)
        r72 = np.interp(th72, ROWANG[i], rr, left=rr[0], right=rr[-1])
        Pfull[i, :, 0] = np.sin(th72) * r72
        Pfull[i, :, 1] = cx.cy - np.cos(th72) * r72
        Pfull[i, :, 2] = P[i, cols // 2, 2]
    add_cloth_chains(cx, "hooded_cloak", Pfull, th72, z_top - 0.12 * k, hem, [cape], share_max=0.75, n_chains=16)
    # hood lying down at the back of the neck + clasp
    nzz, ny = float(L["neck"][2]), float(L["neck"][1])
    hz_ = nzz - 0.05 * k
    back_y = max(_back_y(cx, x, hz_ + dz) for x in (-0.09 * k, 0.0, 0.09 * k) for dz in (-0.07 * k, 0.0, 0.07 * k))
    # hood lying down (AD r84: volume + a visible lining): a soft roll of cloth around the back of the neck whose inner
    # face shows the lining, and the hood's crown folded flat down the back below it
    nzz2 = float(L["neck"][2]) - 0.03 * k
    _rg = cx.ring(nzz2, 0.0, 72)
    rr0 = float(_rg[_rg > 0.02].mean()) + 0.08 * k
    pts = []
    for a_ in np.linspace(0.62 * np.pi, 1.38 * np.pi, 36):          # behind the neck, between the shoulder tops
        r_ = rr0 + 0.012 * k * np.cos(a_ - np.pi)
        pts.append([np.sin(a_) * r_, cx.cy + float(L["neck"][1]) * 0 - np.cos(a_) * r_ * 0.85 + (back_y - cx.cy) * 0.0,
                    nzz2 - 0.02 * k * np.cos(a_ - np.pi) ** 2])
    pts = np.array(pts)
    pts[:, 1] += float(L["neck"][1]) - cx.cy
    pts[:, 2] += 0.3 * np.maximum(0.0, np.abs(pts[:, 0]) - 0.06 * k)      # the ends ride up over the shoulder slope
    m_ring = 14
    tube = []
    for i in range(len(pts)):
        tan = unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])
        c_ = np.array([0.0, float(L["neck"][1]), pts[i][2]])
        out = unit(np.array([pts[i][0] - c_[0], pts[i][1] - c_[1], 0.0]))
        up = np.cross(out, tan)
        up = up if up[2] > 0 else -up
        fade = sm(min(i, len(pts) - 1 - i) / 8.0)                 # tapers into the capelet at both ends
        rt = (0.003 + 0.045 * fade) * k                            # closes to a point at both ends (no open tube)
        # an open fold, not a sausage: the inner (neck-side) half of the section is flattened and turned up so the
        # lining shows above the capelet
        sec = []
        for j in range(m_ring):
            ang = 2 * np.pi * j / m_ring
            ox, oz = np.cos(ang) * 1.2, np.sin(ang)
            if ox < 0:
                ox *= 0.45
                oz = oz * 1.25 + 0.35 * (-ox)
            sec.append(pts[i] + (out * ox + up * oz) * rt)
        tube.append(sec)
    hood = grid("Hood", np.array(tube), closed_u=True)
    # crown: a flattened pouch hanging down the back from the roll
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=1.0,
                                         location=(0, back_y + 0.092 * k, nzz2 - 0.11 * k))
    crown = bpy.context.active_object
    crown.scale = (0.13 * k, 0.05 * k, 0.12 * k)
    cc.select_only(crown)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    hood = join([hood, crown], "Hood")
    # lining: faces that look at the neck / upward on the roll, and the crown's inner face, are the secondary colour
    hco = cc.vcoords(hood)

    def lining(c):
        d_ = np.array([c[0], c[1] - float(L["neck"][1]), 0.0])
        rr = np.hypot(d_[0], d_[1])
        return "secondary" if (c[2] > nzz2 - 0.03 * k and rr < rr0 + 0.002 * k) else "primary"
    set_mats(hood, lambda c: np.array([lining(ci) for ci in c], dtype=object))
    cc.shade_smooth(hood)
    zcl = z_clasp                                                                # clasp at the collarbone
    yc = cx.front_y(0.0, zcl, 0.05 * k)
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.016 * k, depth=0.006 * k, location=(0, yc - 0.003 * k, zcl),
                                        rotation=(math.pi / 2, 0, 0))
    clasp = bpy.context.active_object
    one_mat(clasp, "fixed_brass")
    for o in (cap, hood, clasp):
        cc.transfer_weights(cx.body, o, cx.arm)
    # the capelet rests on the shoulders: arm weights go to the shoulder bones, so lowering the arms slides them out under it
    W = cc.get_weights(cap)
    nv = len(cc.vcoords(cap))
    for side in ("Left", "Right"):
        W.setdefault(side + "Shoulder", np.zeros(nv, np.float32))
        for kn in list(W):
            if kn.startswith(side) and kn != side + "Shoulder":
                # AD r86: the part over the upper arm keeps half its arm weight, so it drapes down with a lowered arm
                # instead of sticking out as a point
                keep = 0.5 if kn == side + "UpperArm" else 0.0
                W[side + "Shoulder"] = W[side + "Shoulder"] + W[kn] * (1 - keep)
                W[kn] = W[kn] * keep
    cc.set_weights(cap, cx.arm, W)
    cc.tidy_weights(cap)
    cloak = join([cap, hood, clasp], "Mantle")
    ncn = unit(snc["no"])
    cx.mask_box((-(wr - 0.035 * k), None, float(L["hips"][2]) + 0.02 * k), (wr - 0.035 * k, None, None),
                extra=[plane(snc["co"] - ncn * 0.055 * k, ncn)])
    return [cloak, cape, shirt], dict(label="Hooded Cloak", colours={"primary": "Cloak", "secondary": "Shirt & hood lining"},
                                fabric={"primary": "fabric_felt", "secondary": "fabric_linen"})


def bot_bloomers(cx):
    """Puffy pantaloons: full through the thigh and knee, gathered into cuffs above the ankle."""
    L, k = cx.L, cx.k
    top = min(cx.waist_z - 0.02 * k, float(L["spine"][2]) + 0.07 * k)
    hem = float(L["ankle"][2]) + 0.06 * k
    band_h, cuff = 0.035 * k, 0.035 * k
    cuts = [dict(co=(0, 0, hem), no=(0, 0, -1)), dict(co=(0, 0, top), no=(0, 0, 1))]
    loops = [dict(co=(0, 0, top - band_h), no=(0, 0, 1), clear=False), dict(co=(0, 0, hem + cuff), no=(0, 0, -1), clear=False)]
    ob = shell_from_body(cx, "Bottom", lambda c: hem - 0.05 < c[2] < top + 0.05 and abs(c[0]) < cx.sx + 0.08, cuts + loops)
    kz, hz = float(L["knee"][2]), float(L["hip"][2])

    def tfun(co):
        z = co[:, 2]
        t = np.full(len(co), 0.012 * k)
        t += 0.032 * k * np.exp(-((z - (kz + 0.08 * k)) / (0.2 * k)) ** 2)
        t += 0.012 * k * np.exp(-((z - (hz - 0.14 * k)) / (0.08 * k)) ** 2)     # fullness starts below the shirt hems
        t *= 1 - 0.65 * sm((hem + cuff + 0.06 * k - z) / (0.08 * k))      # gathered into the cuff
        return t
    fit_off_body(cx, ob, tfun, iters=14, snaps=[((0, 0, hem), (0, 0, 1)), ((0, 0, top), (0, 0, 1))])
    raise_band(ob, lambda co: co[:, 2] < hem + cuff + 1e-4, 0.004 * k)
    raise_band(ob, lambda co: co[:, 2] > top - band_h - 1e-4, 0.0015 * k)
    set_mats(ob, lambda c: np.where((c[:, 2] > top - band_h) | (c[:, 2] < hem + cuff), "secondary", "primary"))
    ob["wr_legs"] = True
    thicken(ob, 0.004 * k, 0.0012 * k)
    cx.mask_box((None, None, hem + 0.03 * k), (None, None, top - 0.03 * k))
    return [ob], dict(label="Puffy Pantaloons", colours={"primary": "Pantaloons", "secondary": "Waistband & cuffs"},
                      fabric={"primary": "fabric_linen", "secondary": "fabric_cotton"})


# ====================================================================== accessories (owner P34: wrap around the body)
def outfit_envelope(cx, skip=("hooded_cloak",), z_max=None):
    """Ray-cast surface of the body UNION every rebuilt top of this build (rest pose): accessories are fitted on its outside so
    straps and bags sit on any top instead of sinking into a sweater. Arms (T-pose) and, with z_max, the head/neck are left out."""
    from mathutils.bvhtree import BVHTree
    arm_x = cx.sx - 0.01 * cx.k                 # shoulder joint: nothing beyond it (T-posed arms, sleeve caps)
    z_max = z_max if z_max is not None else float(cx.L["head"][2])
    verts, faces = [], []

    def add(co, polys):
        off = sum(len(v) for v in verts)
        keep = (np.abs(co[:, 0]) < arm_x) & (co[:, 2] < z_max)
        verts.append(co)
        for p_ in polys:
            if all(keep[i] for i in p_):
                faces.append(tuple(i + off for i in p_))
    add(cx.co, [tuple(p_.vertices) for p_ in cx.body.data.polygons])
    for path in sorted(glob.glob(f"{cc.ROOT}/tools/charart/cache/w3_{cx.build}_*.blend")):
        pid = os.path.basename(path)[len(f"w3_{cx.build}_"):-6]
        mp = f"{META}/{cx.build}_top_{pid}.json"
        if pid in skip or not os.path.exists(mp):
            continue
        with bpy.data.libraries.load(path) as (src, dst):
            dst.objects = [o for o in src.objects if o in ("Top", "Shirt", "Under", "Apron", "Bottom")]
        for o in dst.objects:
            if o is None or o.type != "MESH":
                continue
            add(cc.vcoords(o), [tuple(p_.vertices) for p_ in o.data.polygons])
            bpy.data.objects.remove(o, do_unlink=True)
    allv = np.concatenate(verts)
    return BVHTree.FromPolygons([Vector(v) for v in allv], faces)


def march_in(env, origin, direction, clear, rmax=0.45):
    """Outermost surface point of the envelope on the ray from origin along `direction` (searching inwards from rmax), pushed
    out by `clear`. None if the ray misses."""
    d = Vector(unit(direction))
    start = Vector(np.asarray(origin, np.float64)) + d * rmax
    hit = env.ray_cast(start, -d, rmax)
    if hit[0] is None:
        return None
    return np.array(hit[0]) + np.asarray(d) * clear


def tube_band(name, path, width, up, role):
    """Flat band (3 verts across) along a polyline; `up` (N,3) gives the across direction per point."""
    hw = width / 2
    S_ = np.stack([path - up * hw, path, path + up * hw], 1)
    ob = grid(name, S_)
    one_mat(ob, role)
    return ob


def smooth_path(P, it=4, closed=False):
    P = P.copy()
    for _ in range(it):
        if closed:
            P = (np.roll(P, 1, 0) + 2 * P + np.roll(P, -1, 0)) / 4
        else:
            P[1:-1] = (P[:-2] + 2 * P[1:-1] + P[2:]) / 4
    return P


def acc_satchel(cx):
    """Cross-body bag: a strap from the left shoulder across the chest and back to the right hip, laid on the outside of any
    top (outfit envelope), and a rounded leather bag at the right hip, a little behind the hand."""
    L, k = cx.L, cx.k
    env = outfit_envelope(cx, z_max=float(L["neck"][2]) + 0.02 * k)       # torso only: the strap never climbs the neck
    sx = cx.sx
    c0 = np.array([0.0, cx.cy, (float(L["upper_chest"][2]) + float(L["hips"][2])) / 2])
    a = np.array([-sx + 0.045 * k, cx.cy + 0.005 * k, float(L["shoulder"][2]) + 0.06 * k])      # over the left shoulder
    b = np.array([sx + 0.01 * k, cx.cy + 0.03 * k, float(L["hips"][2]) - 0.01 * k])             # right hip, slightly back
    ax_ = unit(b - a)
    fwd = unit(np.array([0.0, -1.0, 0.0]) - ax_ * np.dot([0.0, -1.0, 0.0], ax_))   # in-plane: towards the front of the torso
    nrm_plane = unit(np.cross(ax_, fwd))              # the strap's width direction
    mid = (a + b) / 2
    pts, dirs = [], []
    n = 96
    for i in range(n):
        t = 2 * np.pi * i / n
        dirv = unit(ax_ * np.cos(t) * 0.62 + fwd * np.sin(t))
        q = march_in(env, mid, dirv, 0.006 * k, rmax=0.5)
        if q is None or abs(q[0]) > sx - 0.02 * k:
            # over the shoulder: never out past the shoulder joint; lay it on the top of the shoulder instead
            q2 = march_in(env, np.array([np.clip(mid[0] + dirv[0] * 0.3, -(sx - 0.05 * k), sx - 0.05 * k), mid[1], mid[2]]),
                          np.array([0.0, dirv[1], abs(dirv[2]) + 0.3]) / np.linalg.norm([0.0, dirv[1], abs(dirv[2]) + 0.3]),
                          0.006 * k, rmax=0.5)
            q = q2 if q2 is not None else (q if q is not None else mid + dirv * 0.2)
        pts.append(q)
    P = smooth_path(np.array(pts), 6, closed=True)
    P = np.vstack([P, P[:1]])
    across = np.repeat(nrm_plane[None, :], len(P), 0)
    strap = tube_band("Strap", P, 0.036 * k, across, "fixed_leather")
    face_outward(strap, mid)
    thicken(strap, 0.004 * k, 0.0012 * k)
    # bag: at the strap's lowest point, outside the envelope
    lo = P[int(np.argmin(P[:, 2]))]
    out = unit(np.array([lo[0], lo[1] - cx.cy, 0.0]))
    surf = march_in(env, np.array([0.0, cx.cy, lo[2] - 0.06 * k]), out, 0.004 * k, rmax=0.5)
    bc = (surf if surf is not None else lo) + out * 0.035 * k
    bc[2] = lo[2] - 0.045 * k
    yaw = np.arctan2(out[0], -out[1])
    bpy.ops.mesh.primitive_cube_add(size=1, location=tuple(map(float, bc)), rotation=(0, 0, float(-yaw)))
    bag = bpy.context.active_object
    bag.scale = (0.2 * k, 0.06 * k, 0.16 * k)
    cc.select_only(bag)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bv = bag.modifiers.new("b", "BEVEL")
    bv.width = 0.02 * k
    bv.segments = 4
    sub = bag.modifiers.new("s", "SUBSURF")
    sub.levels = 1
    cc.apply_mods(bag)
    one_mat(bag, "primary")
    cc.shade_smooth(bag)
    # flap over the top half of the outer face, with a brass stud
    fl_c = bc + out * 0.032 * k + np.array([0, 0, 0.03 * k])
    bpy.ops.mesh.primitive_cube_add(size=1, location=tuple(map(float, fl_c)), rotation=(0, 0, float(-yaw)))
    flap = bpy.context.active_object
    flap.scale = (0.202 * k, 0.012 * k, 0.1 * k)
    cc.select_only(flap)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bv = flap.modifiers.new("b", "BEVEL")
    bv.width = 0.01 * k
    bv.segments = 3
    cc.apply_mods(flap)
    one_mat(flap, "secondary")
    cc.shade_smooth(flap)
    st = bc + out * 0.041 * k - np.array([0, 0, 0.015 * k])
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.009 * k, location=tuple(map(float, st)))
    stud = bpy.context.active_object
    one_mat(stud, "fixed_brass")
    for o in (strap, bag, flap, stud):
        cc.transfer_weights(cx.body, o, cx.arm)
    # the bag rides the hips (a little spine), never an arm or a leg
    for o in (bag, flap, stud):
        co = cc.vcoords(o)
        W = {"Hips": np.full(len(co), 0.75, np.float32), "Spine": np.full(len(co), 0.25, np.float32)}
        cc.set_weights(o, cx.arm, W)
    # the strap: no arm or finger weights (body transfer can pick the upper arm at the shoulder)
    W = cc.get_weights(strap)
    nv = len(cc.vcoords(strap))
    for kn in list(W):
        if any(kn.startswith(s_ + p_) for s_ in ("Left", "Right") for p_ in ("UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle",
                                                                            "Ring", "Little", "UpperLeg", "LowerLeg")):
            sh = "LeftShoulder" if kn.startswith("Left") else "RightShoulder"
            if "Leg" in kn:
                sh = "Hips"
            W.setdefault(sh, np.zeros(nv, np.float32))
            W[sh] = W[sh] + W[kn]
            W[kn] = np.zeros(nv, np.float32)
    cc.set_weights(strap, cx.arm, W)
    cc.tidy_weights(strap)
    sat = join([strap, bag, flap, stud], "Accessory")
    return [sat], dict(label="Forager's Satchel", colours={"primary": "Bag", "secondary": "Flap"},
                       fabric={"primary": "leather", "secondary": "leather"})


def acc_scarf(cx):
    """Knitted scarf: two soft loops around the neck on the outside of any collar, two tails down the chest."""
    L, k = cx.L, cx.k
    env = outfit_envelope(cx)
    nz, ny = float(L["neck"][2]), float(L["neck"][1])
    loops = []
    for dz, r_tube, tilt in ((-0.035 * k, 0.019 * k, 0.10), (-0.002 * k, 0.016 * k, 0.05)):
        pts = []
        n = 64
        for i in range(n):
            t = 2 * np.pi * i / n
            dirv = np.array([np.sin(t), -np.cos(t), 0.0])
            zc = nz + dz - tilt * 0.1 * np.cos(t) * k       # a little lower at the front
            # owner P49: the loops read as a flat ring floating over the shoulders: they hug the neck/collar now
            # (search from 12-13 cm out, so a capelet's shoulders or a lying hood no longer push the loop wide)
            q = march_in(env, np.array([0.0, ny, zc]), dirv, r_tube + 0.003 * k, rmax=(0.12 if dz < -0.01 else 0.105) * k)
            if q is None:
                q = np.array([0.0, ny, zc]) + dirv * 0.09 * k
            pts.append(q)
        P = smooth_path(np.array(pts), 4, closed=True)
        # sweep a circle along the closed loop
        m = 10
        ring = []
        for i in range(n):
            tan = unit(P[(i + 1) % n] - P[i - 1])
            out = unit(np.cross(tan, [0, 0, 1]))
            if np.dot(out, P[i] - np.array([0, ny, P[i][2]])) < 0:
                out = -out
            up = np.cross(out, tan)
            ring.append([P[i] + (out * np.cos(2 * np.pi * j / m) + up * np.sin(2 * np.pi * j / m)) * r_tube for j in range(m)])
        R = np.array(ring)
        ob = grid("Loop", R, closed_u=True)
        me = ob.data
        # close along the loop (last ring -> first ring)
        import bmesh as _bm
        bm = _bm.new()
        bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        last = [bm.verts[(n - 1) * m + j] for j in range(m)]
        first = [bm.verts[j] for j in range(m)]
        for j in range(m):
            bm.faces.new((last[j], last[(j + 1) % m], first[(j + 1) % m], first[j]))
        _bm.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        one_mat(ob, "primary")
        cc.shade_smooth(ob)
        loops.append(ob)
    # tails: flat knitted bands from the front of the loop down the chest, one a little longer
    tails = []
    for sgn, ln in ((1, 0.26), (-1, 0.20)):
        path = []
        for f in np.linspace(0, 1, 18):
            z = nz - 0.045 * k - ln * k * f
            x = sgn * (0.03 + 0.025 * f) * k
            q = march_in(env, np.array([x, cx.cy, z]), np.array([0.0, -1.0, 0.0]), 0.012 * k, rmax=0.4)
            path.append(q if q is not None else np.array([x, cx.cy - 0.15, z]))
        path = smooth_path(np.array(path), 3)
        across = np.repeat(np.array([[1.0, 0.0, 0.0]]), len(path), 0)
        t_ = tube_band("Tail", path, 0.075 * k, across, "primary")
        face_outward(t_, np.array([0.0, cx.cy, nz - 0.1]))
        thicken(t_, 0.008 * k, 0.003 * k)
        tails.append(t_)
    for o in loops + tails:
        cc.transfer_weights(cx.body, o, cx.arm)
    for o in loops:
        co = cc.vcoords(o)
        t = np.clip((co[:, 2] - (nz - 0.05 * k)) / (0.07 * k), 0, 1)
        cc.set_weights(o, cx.arm, {"Neck": t * 0.6, "UpperChest": 1 - t * 0.6})
    for o in tails:
        co = cc.vcoords(o)
        t = np.clip((nz - 0.05 * k - co[:, 2]) / (0.2 * k), 0, 1)
        cc.set_weights(o, cx.arm, {"UpperChest": 1 - 0.5 * t, "Chest": 0.5 * t})
    sc = join(loops + tails, "Accessory")
    set_mats(sc, lambda c: np.where(np.sin(c[:, 2] * 70 / k) > 0.55, "secondary", "primary"))
    return [sc], dict(label="Knitted Scarf", colours={"primary": "Scarf", "secondary": "Stripes"},
                      fabric={"primary": "fabric_knit", "secondary": "fabric_knit"})


# ====================================================================== SPEC v25: designed masculine counterparts (<build>_m bodies)
def m_top_apron_smock(cx):
    """Apron Smock (masculine apron_dress, AD r78): a work outfit, not a dress. A rolled-sleeve work shirt tucked into
    straight trousers (part of this one-piece, so it still replaces the bottoms), with a long bib apron over them, straps
    crossing the back. Primary = shirt AND trousers (the dress colour), secondary = apron (the dress's apron colour)."""
    L, k = cx.L, cx.k
    hz = float(L["hips"][2])
    sl = abs(float(L["elbow"][0])) + 0.04 * k                    # rolled to just below the elbow
    shirt, col, nc = _tee_shell(cx, "Shirt", hz - 0.01 * k, sl, drop=0.045, col_w=0.016, cuff_w=0.04)
    in_cuff = lambda c: np.abs(c[:, 0]) > sl - 0.04 * k
    set_mats(shirt, lambda c: np.where(col(c) | in_cuff(c), "secondary", "primary"))
    thicken(shirt, 0.0035 * k, 0.0011 * k)
    mask_before = list(cx.mask)
    legs_obs, _m = bot_trousers(cx, base=0.014)
    cx.mask = mask_before
    legs = legs_obs[0]
    REST.pop(legs.name, None)
    one_mat(legs, "primary")
    wz = cx.waist_z
    n = 72
    th = np.linspace(0, 2 * np.pi, n, endpoint=False)
    ap_bot = float(L["knee"][2]) - 0.03 * k
    wb, apron, bib, straps, bow, rw = make_apron(cx, wz, th, ap_bot, clear=0.046, extra=0.006, flare=(0.08, 0.10), wave=0.01,
                                                 lift=0.01, band_clear=0.03, bib_clear=0.03, strap_clear=0.03, bib_w=0.115,
                                                 bib_top=0.06, half_ang=0.34 * np.pi, with_bow=False)
    for o in (apron, wb, bib, *straps):
        cc.transfer_weights(cx.body, o, cx.arm)
    skirt_weights(cx, apron, wz)
    P_ch, th_ch = skirt_surface(cx, wz, ap_bot, clear=0.046, flare=(0.08, 0.10), wave=0.01)
    add_cloth_chains(cx, "apron_smock", P_ch, th_ch, wz - 0.05 * k, ap_bot, [apron], share_max=0.95, ramp=0.35, n_chains=24)
    apr = join([apron, wb, bib, *straps], "Apron")
    cx.cover = [[plane((0, cx.cy - 0.03 * k, 0), (0, 1, 0)), (0, 0, -1, float(L["knee"][2]) + 0.10 * k), (0, 0, 1, -(wz - 0.06 * k)),
                 (1, 0, 0, -0.095 * k), (-1, 0, 0, -0.095 * k)]]
    ncn = unit(nc["no"])
    cx.mask_box((-(sl - 0.03 * k), None, hz + 0.03 * k), (sl - 0.03 * k, None, None), extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    cx.mask_box((None, None, float(L["ankle"][2]) + 0.12 * k), (None, None, hz + 0.05 * k))
    return [shirt, legs, apr], dict(label="Apron Smock", replaces=["bottom"], colours={"primary": "Shirt & trousers", "secondary": "Apron"},
                                    fabric={"primary": "fabric_cotton", "secondary": "fabric_linen"})


def m_top_puffy_shirt(cx):
    """Puffy-Sleeve Shirt (masculine blouse): long full sleeves puffed at the upper arm and gathered into cuffs, under a short
    laced waistcoat in the secondary colour (the blouse's bodice)."""
    L, k = cx.L, cx.k
    hem = float(L["hips"][2]) - 0.005 * k
    wr = abs(float(L["wrist"][0])) - 0.012 * k
    nc = neck_cut(cx, drop=0.06, dz=-0.006, width=0.01)
    ncn = unit(nc["no"])
    cuts = [dict(co=(0, 0, hem), no=(0, 0, -1)), nc] + sleeve_cut(cx, wr)
    loops = [dict(co=nc["co"] - ncn * 0.014 * k, no=ncn, clear=False, within=nc["within"])]
    for c in sleeve_cut(cx, wr - 0.04 * k):
        c["clear"] = False
        loops.append(c)
    shirt = shell_from_body(cx, "Shirt", lambda c: c[2] > hem - 0.05 and c[2] < L["head"][2] and abs(c[0]) < wr + 0.06, cuts + loops)
    ex = abs(float(L["elbow"][0]))

    def tfun(co):
        x = np.abs(co[:, 0])
        t = np.full(len(co), 0.010 * k)
        t += 0.011 * k * np.exp(-((x - (cx.sx + 0.08 * k)) / (0.055 * k)) ** 2) * (x > cx.sx - 0.02 * k)    # full upper sleeve (AD r78: not a costume puff)
        t += 0.006 * k * np.exp(-((x - (ex + 0.12 * k)) / (0.06 * k)) ** 2)                                  # softer forearm
        t -= 0.005 * k * np.exp(-((x - ex) / (0.035 * k)) ** 2) * (x > cx.sx)                                # AD r84: no balloon at the elbow
        t *= 1 - 0.55 * sm((x - (wr - 0.07 * k)) / (0.04 * k))                                               # gathered at the cuff
        t += 0.012 * k * sm((hem + 0.10 * k - co[:, 2]) / (0.10 * k)) * (x < cx.sx + 0.02)
        return t
    snaps = [((0, 0, hem), (0, 0, 1))] + [(c["co"], c["no"]) for c in sleeve_cut(cx, wr)] + [(nc["co"], nc["no"])]
    fit_off_body(cx, shirt, tfun, iters=14, snaps=snaps)
    col = in_collar(cx, nc, 0.014 * k)
    in_cuff = lambda co: np.abs(co[:, 0]) > wr - 0.04 * k - 1e-4
    raise_band(shirt, lambda co: col(co) | in_cuff(co), 0.003 * k)
    set_mats(shirt, lambda c: np.full(len(c), "primary", dtype=object))
    thicken(shirt, 0.0035 * k, 0.0011 * k)
    vhem = float(L["hips"][2]) + 0.03 * k                         # waistcoat to the hips: one straight front, no step at the chest
    wv0, wv1 = 0.012 * k, 0.045 * k                                # narrow V: the waistcoat covers the chest evenly
    vest, vnc = _open_front_shell(cx, "Top", vhem, cx.sx - 0.015 * k, 0.019, wv0, wv1, drop=0.01)
    set_mats(vest, lambda c: np.full(len(c), "secondary", dtype=object))
    thicken(vest, 0.005 * k, 0.0016 * k)
    lace = []
    for z in np.linspace(vhem + 0.03 * k, float(L["chest"][2]) - 0.01 * k, 4):
        w = wv0 + (wv1 - wv0) * (z - vhem) / (vnc["co"][2] - vhem) + 0.008 * k
        for sgn in (1, -1):
            y = cx.front_y(sgn * w, z, 0.044 * k)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.0055 * k, location=(sgn * w, y, z))
            o = bpy.context.active_object
            one_mat(o, "fixed_lace")
            cc.transfer_weights(cx.body, o, cx.arm)
            lace.append(o)
        if len(lace) >= 2:
            a_, b_ = np.array(lace[-2].location), np.array(lace[-1].location)
            bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.0022 * k, depth=float(np.linalg.norm(b_ - a_)),
                                                location=tuple((a_ + b_) / 2), rotation=(0, math.pi / 2, 0))
            o = bpy.context.active_object
            one_mat(o, "fixed_lace")
            cc.transfer_weights(cx.body, o, cx.arm)
            lace.append(o)
    top = join([vest] + lace, "Top")
    cx.mask_box((-(wr - 0.035 * k), None, hem + 0.03 * k), (wr - 0.035 * k, None, None), extra=[plane(nc["co"] - ncn * 0.055 * k, ncn)])
    return [top, shirt], dict(label="Puffy-Sleeve Shirt", colours={"primary": "Shirt", "secondary": "Waistcoat"},
                              fabric={"primary": "fabric_linen", "secondary": "fabric_felt"})


def m_bot_kilt(cx):
    """Twirl Kilt (masculine skirt, AD r78): a heavy pleated kilt. Flat apron panel at the front, deep knife pleats round the
    sides and back (a sawtooth, constant from hip to hem: pleats are pressed, they do not grow), knee length with a clean
    hem band, a wide leather belt with a buckle and a sporran pouch in front."""
    L, k = cx.L, cx.k
    top = cx.waist_z
    hem = float(L["knee"][2]) + 0.03 * k
    n, rows = 336, 20
    th = np.linspace(0, 2 * np.pi, n, endpoint=False)
    start = float(L["hips"][2]) - 0.04 * k
    P = np.zeros((rows, n, 3))
    prev = None
    npl = 56                                                                 # fine knife pleats (~1 cm each at the back)
    front = (np.abs(((th + np.pi) % (2 * np.pi)) - np.pi) < 0.55)           # flat front apron panel (+-31 deg)
    saw = ((th * npl / (2 * np.pi)) % 1.0)
    pleat = np.where(front, 0.0, 0.0055 * k * (saw - 0.5) * 2)             # knife pleats: a sawtooth +-5.5 mm
    for i in range(rows):
        t = i / (rows - 1)
        z = top + (hem - top) * t
        rb = smooth_ring(cx.ring(z, 0.006 * k, n), 1)
        if prev is not None:
            rb = np.where(rb > 0.02, rb, prev)
        hipr = smooth_ring(cx.ring(start, 0.016 * k, n), 2)
        r = rb if z > start else np.maximum(rb, hipr + 0.01 * k * sm((start - z) / (0.2 * k)))
        r = np.maximum(r, prev - 0.002 * k) if prev is not None else r
        prev = r
        rr = r + pleat * sm((start + 0.03 * k - z) / (0.06 * k)) + 0.012 * k * sm((start - z) / (0.1 * k))
        raw = cx.ring(z, 0.006 * k, n)
        rr = np.maximum(rr, np.where(raw > 0.02, raw, 0.0))          # a pleat valley never dips into the hip
        P[i, :, 0] = np.sin(th) * rr
        P[i, :, 1] = cx.cy - np.cos(th) * rr
        P[i, :, 2] = z
    sk = grid("Bottom", P, closed_u=True)
    face_outward(sk, (0, cx.cy, (top + hem) / 2))
    me = sk.data
    me.materials.append(cc.material("primary"))
    me.materials.append(cc.material("secondary"))
    idx = np.array([1 if (i // n) >= rows - 3 else 0 for i in range(len(me.polygons))], np.int32)    # hem band
    me.polygons.foreach_set("material_index", idx)
    thicken(sk, 0.007 * k, 0.0022 * k)
    cc.transfer_weights(cx.body, sk, cx.arm)
    # a heavy wool kilt: a strong leg share so a raised knee carries the front panel (a weak share let the knee poke
    # through in the run/swing, AD r80 re-shoot) with a wider, soft left/right split so the hem does not tear open
    # between the legs. cloth_spring.gd _follow_params mirrors these numbers.
    skirt_weights(cx, sk, top, leg_max=0.88, split=0.22, shin_max=0.30)     # AD r88: a little softer, no hard lift on the thigh
    # Producer r93: from behind the sturdy kilt split into two short trouser legs. The back panel follows the legs
    # much less (45 %), so it hangs as one piece behind a stride. cloth_spring.gd _follow_params mirrors it.
    _co = cc.vcoords(sk)
    _W = cc.get_weights(sk)
    back = sm((_co[:, 1] - cx.cy) / 0.06)
    keep = 1.0 - 0.55 * back
    moved = np.zeros(len(_co), np.float32)
    for kn in ("LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"):
        if kn in _W:
            moved += _W[kn] * (1 - keep)
            _W[kn] = _W[kn] * keep
    _W["Hips"] = _W.get("Hips", np.zeros(len(_co), np.float32)) + moved
    cc.set_weights(sk, cx.arm, _W)
    cc.tidy_weights(sk)
    add_cloth_chains(cx, "kilt", P, th, start, hem, [sk], share_max=0.35, n_chains=16)
    # knee socks: a shell of the shin from just below the knee to the ankle, turned-down cuff in the secondary colour
    s_top = float(L["knee"][2]) + 0.005 * k          # Producer r93: over the knee, so no gap shows under the hem in a stride
    s_bot = float(L["ankle"][2]) + 0.02 * k
    cuts = [dict(co=(0, 0, s_top), no=(0, 0, 1)), dict(co=(0, 0, s_bot), no=(0, 0, -1))]
    loops = [dict(co=(0, 0, s_top - 0.04 * k), no=(0, 0, 1), clear=False)]
    socks = shell_from_body(cx, "Socks", lambda c: s_bot - 0.05 < c[2] < s_top + 0.05, cuts + loops)
    fit_off_body(cx, socks, lambda co: np.full(len(co), 0.004 * k), iters=8, snaps=[((0, 0, s_top), (0, 0, 1)), ((0, 0, s_bot), (0, 0, 1))])
    raise_band(socks, lambda co: co[:, 2] > s_top - 0.04 * k - 1e-4, 0.004 * k)
    set_mats(socks, lambda c: np.full(len(c), "fixed_lace", dtype=object))     # cream knit, cuff included
    thicken(socks, 0.003 * k, 0.001 * k)
    cc.transfer_weights(cx.body, socks, cx.arm)
    socks["wr_legs"] = True
    cx.mask_box((None, None, s_bot + 0.01 * k), (None, None, s_top - 0.02 * k))
    # belt + buckle + sporran
    rows_b = np.array([0.022, 0.018, 0.0, -0.018, -0.022]) * k
    outs = np.array([0.008, 0.014, 0.016, 0.014, 0.008]) * k
    thb = np.linspace(0, 2 * np.pi, 72, endpoint=False)
    rw = smooth_ring(cx.ring(top, 0.01 * k, 72), 3)
    B = np.zeros((5, 72, 3))
    for i in range(5):
        rr = np.maximum(smooth_ring(cx.ring(top + rows_b[i], 0.01 * k, 72), 3), rw - 0.004 * k) + outs[i]
        B[i, :, 0] = np.sin(thb) * rr
        B[i, :, 1] = cx.cy - np.cos(thb) * rr
        B[i, :, 2] = top + rows_b[i]
    belt = grid("Belt", B, closed_u=True)
    face_outward(belt, (0, cx.cy, top))
    one_mat(belt, "fixed_leather")
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, cx.cy - float(rw[0]) - 0.021 * k, top))
    bk = bpy.context.active_object
    bk.scale = (0.04 * k, 0.006 * k, 0.034 * k)
    cc.select_only(bk)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bv = bk.modifiers.new("b", "BEVEL")
    bv.width = 0.003 * k
    bv.segments = 2
    cc.apply_mods(bk)
    one_mat(bk, "fixed_brass")
    yfront = float(P[3, 0, 1])
    sp_z = top - 0.12 * k
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=1.0, location=(0, yfront - 0.03 * k, sp_z))
    spo = bpy.context.active_object
    spo.scale = (0.06 * k, 0.022 * k, 0.075 * k)
    cc.select_only(spo)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    one_mat(spo, "secondary")
    cc.shade_smooth(spo)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=1.0, location=(0, yfront - 0.044 * k, sp_z + 0.04 * k))
    flap = bpy.context.active_object
    flap.scale = (0.062 * k, 0.012 * k, 0.034 * k)
    cc.select_only(flap)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    one_mat(flap, "fixed_leather")
    cc.shade_smooth(flap)
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.0025 * k, depth=0.11 * k, location=(0, yfront - 0.012 * k, top - 0.05 * k))
    chain = bpy.context.active_object
    one_mat(chain, "fixed_leather")
    for o in (belt, bk, spo, flap, chain):
        cc.transfer_weights(cx.body, o, cx.arm)
        co = cc.vcoords(o)
        cc.set_weights(o, cx.arm, {"Hips": np.ones(len(co), np.float32)})
    kilt = join([sk, belt, bk, spo, flap, chain, socks], "Bottom")
    # AD r90: the body is hidden only where the kilt never lifts (hips / top of the thigh). Hiding down to the knee
    # left see-through holes over the thigh when a lunge or swing lifted the front panel.
    cx.mask_box((None, None, float(L["hip"][2]) - 0.04 * k), (None, None, top - 0.03 * k))
    return [kilt], dict(label="Twirl Kilt", colours={"primary": "Kilt", "secondary": "Hem & sporran"},
                        fabric={"primary": "fabric_linen", "secondary": "fabric_cotton"})


def m_bot_robe_trousers(cx):
    """Meadow Robe Trousers (masculine long skirt): wide-leg, ankle-length flowing trousers; the skirt's tiers become two bands."""
    L, k = cx.L, cx.k
    top = min(cx.waist_z - 0.02 * k, float(L["spine"][2]) + 0.07 * k)
    obs, meta = bot_trousers(cx, base=0.016, top=top)
    ob = obs[0]
    kz, az = float(L["knee"][2]), float(L["ankle"][2])
    zt = (kz + az) / 2
    # the waistband and the turned-up hem (bot_trousers' rest-space bands) carry the secondary colour
    co = cc.vcoords(ob)
    kx = abs(float(L["knee"][0]))
    s_ = 1 + 0.55 * sm((kz + 0.1 * k - co[:, 2]) / (0.35 * k))      # widen each leg below the knee around its own axis
    side = np.sign(co[:, 0])
    co[:, 0] = side * kx + (co[:, 0] - side * kx) * s_
    co[:, 1] = float(L["knee"][1]) + (co[:, 1] - float(L["knee"][1])) * s_
    cc.set_vcoords(ob, co)
    meta.update(label="Meadow Robe Trousers", colours={"primary": "Trousers", "secondary": "Bands"},
                fabric={"primary": "fabric_linen", "secondary": "fabric_linen"})
    return [ob], meta


MASC = {("top", "apron_dress"): m_top_apron_smock, ("top", "blouse"): m_top_puffy_shirt,
        ("bottom", "skirt"): m_bot_kilt, ("bottom", "long_skirt"): m_bot_robe_trousers}


# ====================================================================== cloth sway chains (cloth_spring.gd)
def add_cloth_chains(cx, pid, P, th, z_pivot, z_hem, obs, n_chains=12, share_max=0.4, ramp=1.0):
    """Chains Cloth_<pid>_<kk>_1 (pivot on the ring at z_pivot) -> _2 (hem), parented to Hips, and give every vertex of
    `obs` below z_pivot a share of them (0 at the pivot ring, share_max at the hem), split between the two nearest
    chains by angle. The rest of each weight stays on the legs/hips, so the sway rides on the leg-following shape."""
    arm = cx.arm
    cc.select_only(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    n = P.shape[1]
    zs = P[:, 0, 2]
    ip = int(np.argmin(np.abs(zs - z_pivot)))
    names = []
    for kk in range(n_chains):
        j = int(round(kk * n / n_chains)) % n
        a = P[ip, j]
        b = P[-1, j]
        nm = f"Cloth_{pid}_{kk:02d}"
        b1 = eb.new(nm + "_1")
        b1.head, b1.tail = tuple(a), tuple(b)
        b1.parent = eb["Hips"]
        b1.use_deform = True
        b2 = eb.new(nm + "_2")
        b2.head, b2.tail = tuple(b), tuple(b + np.array([0, 0, -0.03 * cx.k]))
        b2.parent = b1
        b2.use_deform = False
        names.append(nm + "_1")
    bpy.ops.object.mode_set(mode="OBJECT")
    for ob in obs:
        co = cc.vcoords(ob)
        Wt = cc.get_weights(ob)
        nv = len(co)
        for nm in names:
            Wt.setdefault(nm, np.zeros(nv, np.float32))
        t = np.clip((z_pivot - co[:, 2]) / (z_pivot - z_hem), 0, 1)
        share = share_max * sm(t) ** ramp
        phi = np.arctan2(co[:, 0], -(co[:, 1] - cx.cy)) % (2 * np.pi)
        f = phi / (2 * np.pi) * n_chains
        k0 = np.floor(f).astype(int) % n_chains
        k1 = (k0 + 1) % n_chains
        w = f - np.floor(f)
        for kname in list(Wt):
            if kname not in names:
                Wt[kname] = Wt[kname] * (1 - share)
        for kk, nm in enumerate(names):
            Wt[nm] = Wt[nm] + share * ((k0 == kk) * (1 - w) + (k1 == kk) * w)
        cc.set_weights(ob, arm, Wt)
        cc.tidy_weights(ob)
    return names


REGISTRY = {"top": {"apron_dress": top_apron_dress, "sweater": top_sweater, "tshirt": top_tee, "blouse": top_blouse,
                    "work_apron": top_work_apron, "cardigan": top_cardigan, "tunic": top_tunic, "overalls": top_overalls,
                    "vest_shirt": top_vest_shirt, "raincoat": top_raincoat, "hooded_cloak": top_hooded_cloak},
            "bottom": {"trousers": bot_trousers, "shorts": bot_shorts, "skirt": bot_skirt, "long_skirt": bot_long_skirt,
                       "work_trousers": bot_work_trousers, "bloomers": bot_bloomers},
            "shoes": {"wellies": shoe_wellies},
            "acc": {"satchel": acc_satchel, "scarf": acc_scarf}}


FOLDER = {"top": "top", "bottom": "bottom", "shoes": "shoes"}


def out_path(slot, pid, build):
    return f"{OUT2}/{slot}/{pid}.glb" if build == "slim" else f"{OUT2}/{slot}/{build}/{pid}.glb"


def export(path, arm, obs):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    cc.rest_pose(arm)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=path, use_selection=True, export_animations=False, export_skins=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_morph=True, export_morph_normal=True, export_tangents=True,
        export_influence_nb=4, export_yup=True, export_apply=False, export_materials="EXPORT", export_image_format="NONE")


def _tri_tree(co, ob):
    from mathutils.bvhtree import BVHTree
    tris = []
    for p in ob.data.polygons:
        vs = list(p.vertices)
        for i in range(1, len(vs) - 1):
            tris.append((vs[0], vs[i], vs[i + 1]))
    return BVHTree.FromPolygons([Vector(c) for c in co], tris)


def _adjacency(ob):
    n = len(ob.data.vertices)
    e = np.zeros(len(ob.data.edges) * 2, np.int64)
    ob.data.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    return e, n


def _spread(delta, ob, iters=4):
    """Smooth falloff of a per-vertex offset over the mesh so a settled patch has no crease."""
    e, n = _adjacency(ob)
    for _ in range(iters):
        acc = np.zeros(n)
        cnt = np.zeros(n)
        np.add.at(acc, e[:, 0], delta[e[:, 1]])
        np.add.at(acc, e[:, 1], delta[e[:, 0]])
        np.add.at(cnt, e[:, 0], 1)
        np.add.at(cnt, e[:, 1], 1)
        delta = np.maximum(delta, 0.6 * acc / np.maximum(cnt, 1))
    return delta


# layer order of a top's own meshes, inside out (Under = the cardigan's shirt, Bottom = the overalls' bib and legs)
LAYER_RANK = {"Under": 0, "Shirt": 0, "Top": 1, "Bottom": 1, "Apron": 2, "Mantle": 2}


def settle_layers(cx, obs, gap=0.006, floor=0.0015, reach=0.03):
    """Owner P49: an inner layer (the Shirt) must never show through an outer layer of the same top (capelet, vest,
    bib, apron). Along the body normal through each shirt vertex, the shirt is pulled in to sit `gap` under the outer
    layer's inner surface (never closer than `floor` to the skin); where that is not enough the outer layer is pushed
    out instead. Offsets are spread over the neighbours so nothing creases. Rest pose (what the creator shows); the
    shared skin weights keep the order in motion. tools/charart/wardrobe_layer_test.py checks the exported result."""
    rank = lambda o: LAYER_RANK.get(o.name.split(".")[0], 1)
    meshes = [o for o in obs if o.type == "MESH" and o.name.split(".")[0] in LAYER_RANK]
    if len({rank(o) for o in meshes}) < 2:
        return
    dg = bpy.context.evaluated_depsgraph_get()
    bme = cx.body.evaluated_get(dg).to_mesh()
    bco = np.array([cx.body.matrix_world @ v.co for v in bme.vertices])
    btree = _tri_tree(bco, cx.body)

    def frame(co):
        Q, D, L = [], [], []
        for p in co:
            pv = Vector(p)
            q, nb, _i, _d = btree.find_nearest(pv)
            d = pv - q
            Q.append(q)
            L.append(d.length)
            D.append(d.normalized() if d.length > 1e-6 else nb.normalized())
        return Q, D, np.array(L)

    for sh in sorted(meshes, key=rank, reverse=True):          # the apron first, then the top under it, then the shirt
        outers = [o for o in meshes if rank(o) > rank(sh)]
        if not outers:
            continue
        sco = cc.vcoords(sh)
        Q, D, Ls = frame(sco)
        want = Ls.copy()
        for o in outers:
            tree = _tri_tree(cc.vcoords(o), o)
            for i in range(len(sco)):
                hit = tree.ray_cast(Q[i] + D[i] * 0.0005, D[i], 0.08)
                if hit[0] is None:
                    continue
                t = (hit[0] - Q[i]).length
                if t > Ls[i] + reach:
                    continue
                if Ls[i] > t - gap:
                    want[i] = min(want[i], max(t - gap, floor))
        pull = _spread(np.maximum(Ls - want, 0.0), sh)
        newL = np.maximum(Ls - pull, np.minimum(Ls, floor))
        moved = int((pull > 1e-4).sum())
        nco = np.array([np.array(Q[i]) + np.array(D[i]) * newL[i] for i in range(len(sco))])
        inside = (cx.sdf(nco) < np.minimum(cx.sdf(sco), floor)) & (np.linalg.norm(nco - sco, axis=1) > 1e-5)   # never into the body
        nco[inside] = sco[inside]
        cc.set_vcoords(sh, nco)
        # what is still too close: push the outer layer out over the settled shirt
        stree = _tri_tree(cc.vcoords(sh), sh)
        pushed = 0
        for o in outers:
            oco = cc.vcoords(o)
            OQ, OD, OL = frame(oco)
            need = np.zeros(len(oco))
            for i in range(len(oco)):
                hit = stree.ray_cast(OQ[i] + OD[i] * 0.0005, OD[i], OL[i] + 0.02)
                if hit[0] is None:
                    continue
                t = (hit[0] - OQ[i]).length
                if t > OL[i] - 0.002 and t < OL[i] + 0.01:      # the shirt reaches the outer layer here
                    need[i] = t + gap - OL[i]
            need = _spread(np.maximum(need, 0.0), o)
            pushed += int((need > 1e-4).sum())
            nco = np.array([np.array(OQ[i]) + np.array(OD[i]) * (OL[i] + need[i]) for i in range(len(oco))])
            moved_o = np.linalg.norm(nco - oco, axis=1) > 1e-5
            bad = moved_o & (cx.sdf(nco) < np.minimum(cx.sdf(oco), floor))   # never move cloth into the body
            nco[bad] = oco[bad]
            cc.set_vcoords(o, nco)
        print(f"settle_layers {cx.pid}: {sh.name} verts pulled in {moved}, outer verts pushed out {pushed}")



def _follow_params(name):
    """Mirror of cloth_spring.gd _follow_params."""
    if "kilt" in name:
        return (0.88, 0.22, 0.30, 0.45)
    if "hooded_cloak" in name:
        return (0.6, 0.3, 0.2, 1.0)
    return (0.86, 0.15, 0.34, 1.0)


def _pose_cloth_chains(cx):
    """Point each Cloth_*_1 bone at the tip position the runtime spring settles on (the leg-following target of
    cloth_spring.gd _leg_follow), so a posed preview / bake matches the game at rest."""
    arm = cx.arm
    bones = arm.data.bones
    need = ("Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg")
    if any(n not in bones for n in need):
        return
    hipz = bones["Hips"].head_local.z
    kk = max(hipz / 0.988, 0.3)
    hz = bones["LeftUpperLeg"].head_local.z
    kz = bones["LeftLowerLeg"].head_local.z
    M = {n: arm.pose.bones[n].matrix @ bones[n].matrix_local.inverted() for n in need}
    for b in bones:
        if not (b.name.startswith("Cloth_") and b.name.endswith("_1")):
            continue
        tipn = b.name[:-2] + "_2"
        if tipn not in bones:
            continue
        lm, sp, shm, back = _follow_params(b.name)
        tr = bones[tipn].head_local
        leg = lm * float(sm((hz + 0.04 * kk - tr.z) / (0.24 * kk)))
        if back < 1.0:
            leg *= 1.0 + (back - 1.0) * float(sm(tr.y / 0.06))          # Blender +Y is the back
        shin = shm * float(sm((kz + 0.03 * kk - tr.z) / (0.16 * kk)))
        side = float(sm((tr.x + sp * 0.5 * kk) / (sp * kk)))
        ws = {"Hips": 1 - leg, "LeftUpperLeg": leg * side * (1 - shin), "RightUpperLeg": leg * (1 - side) * (1 - shin),
              "LeftLowerLeg": leg * side * shin, "RightLowerLeg": leg * (1 - side) * shin}
        tgt = Vector((0, 0, 0))
        for n, w in ws.items():
            tgt += (M[n] @ tr) * w
        pb = arm.pose.bones[b.name]
        head = pb.matrix.translation.copy()
        cur = (pb.matrix.to_3x3() @ Vector((0, 1, 0))).normalized()
        want = (tgt - head).normalized()
        rot = cur.rotation_difference(want).to_matrix().to_4x4()
        mtx = pb.matrix.copy()
        new = rot @ mtx.to_3x3().to_4x4()
        new.translation = head
        pb.matrix = new
    bpy.context.view_layer.update()


SIT_CLIP = f"{cc.ROOT}/tools/anim/baked_humanoid/sit_ground_idle.json"
# corrective drape shapes: "sit_side" = the skirt outfits' side-saddle sit (hv/sit_side_idle joints dumped from the engine
# by tests/wardrobe_pose_dump.tscn), "sit_cross" = the NPC ground sit (hv/sit_ground_idle, cross-legged)
# AD r97: skirt outfits always sit side-saddle (hv/sit_side_idle); the knees-up sit is for trousers only (no shape)
SIT_POSES = (("sit_side", f"{cc.ROOT}/tools/charart/poses/sit_side_full.json"), ("sit_cross", SIT_CLIP))


def bake_sit_shape(cx, obs, slot="bottom"):
    """Returns True when the piece drapes (hanging cloth that got sit shapes): the player then sits side-saddle."""
    done = False
    for key, src in SIT_POSES:
        if os.path.exists(src):
            done = _bake_sit_one(cx, obs, slot, key, src) or done
    return done


def _bake_sit_one(cx, obs, slot, key, src):
    """AD r94: skirt-type cloth follows the thighs, so in the floor sit (the cross-legged sit_ground_idle clip) it stuck
    out as a flat tray or tore. Each piece with cloth below the hips that follows the legs gets a "sit" shape key: at
    the sit pose the cloth lies over the legs like a blanket (a legs-only height field) and pools on the floor beside
    them, solved back into rest space through the vertex's skinning (a corrective shape). cloth_spring.gd sets it from
    how far both thighs are raised."""
    import clip_pose
    from mathutils.bvhtree import BVHTree
    L, k = cx.L, cx.k
    hz = float(L["hips"][2])
    meshes = []
    for o in obs:
        if o.type != "MESH":
            continue
        co = cc.vcoords(o)
        W = cc.get_weights(o)
        legs = [np.asarray(W[n]) for n in ("LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg") if n in W]
        if not legs:
            continue
        legw = sum(legs)
        cloth = sum(np.asarray(W[n]) for n in W if n.startswith("Cloth_")) if any(n.startswith("Cloth_") for n in W) else None
        if cloth is None or float(np.max(cloth)) < 0.01:
            continue                     # no hanging cloth (trousers, overalls legs): never drapes
        single = np.max(np.stack(legs), 0)
        # hanging cloth only: blended between the legs / hips or on a cloth chain; a sock or a trouser leg sits on one bone
        cand = (co[:, 2] < hz - 0.02 * k) & (legw > 0.15) & ((single < 0.85) | (cloth > 0.02))
        if cand.sum() > 40:
            meshes.append((o, co, W, cand))
    if not meshes:
        return False
    cc.rest_pose(cx.arm)
    bpy.context.view_layer.update()
    if "baked_humanoid" in src:
        J = clip_pose.joints(cx.arm, src)
        clip_pose.aim(cx.arm, J, ["Hips", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"])
    else:
        # AD r98: the exact engine transforms (twist included). Pointing bones at joint targets left the thigh twist
        # arbitrary, which rotated every solved delta (the clumped / spiky hem in-engine). Per-build dump if present.
        pb = src.replace(".json", f"_{cx.build}.json") if hasattr(cx, "build") else src
        sk_path = f"{cc.ROOT}/tools/charart/poses/sit_side_skin_{cx.build}.json"
        if os.path.exists(sk_path):        # exact engine skinning matrices (bone pose * bind): preferred
            clip_pose.apply_skin_dump(cx.arm, sk_path)
        else:
            clip_pose.apply_dump_full(cx.arm, pb if os.path.exists(pb) else src)
    _pose_cloth_chains(cx)
    dg = bpy.context.evaluated_depsgraph_get()
    bme = cx.body.evaluated_get(dg).to_mesh()
    bco = np.array([tuple(cx.body.matrix_world @ v.co) for v in bme.vertices])
    BW = cc.get_weights(cx.body)
    legb = sum(BW[n] for n in BW if any(t in n for t in ("UpperLeg", "LowerLeg", "Foot", "Toes")))
    legb = np.asarray(legb) + np.asarray(BW.get("Hips", 0.0)) * 0.0
    is_leg = legb > 0.5
    tris = []
    for p_ in bme.polygons:
        vs = list(p_.vertices)
        if all(is_leg[v] for v in vs):
            tris += [(vs[0], vs[i], vs[i + 1]) for i in range(1, len(vs) - 1)]
    tree = BVHTree.FromPolygons([Vector(c) for c in bco], tris)
    floor = float(bco[is_leg][:, 2].min()) + 0.004 * k
    clear = 0.014 * k
    mats = {pb.name: np.array(pb.matrix @ cx.arm.data.bones[pb.name].matrix_local.inverted()) for pb in cx.arm.pose.bones}
    from scipy.spatial import cKDTree
    top = float(bco[:, 2].max()) + 0.1
    disk = [(0, 0)] + [(0.022 * k * math.cos(a), 0.022 * k * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)]
    rec = []
    for o, co, W, cand in meshes:
        me = o.evaluated_get(dg).to_mesh()
        P = np.array([tuple(o.matrix_world @ v.co) for v in me.vertices])
        f = sm((hz - 0.02 * k - co[:, 2]) / (0.1 * k)) * cand
        zlo = float(co[cand][:, 2].min())
        # rings keep their order where they pool (upper rings a little higher), so the pooled cloth does not crumple
        stack = 0.03 * k * np.clip((co[:, 2] - zlo) / max(hz - zlo, 0.05), 0, 1)
        need = P[:, 2].copy()
        for i in np.nonzero(f > 0)[0]:
            h = floor
            for dx, dy in disk:                  # the highest leg surface around the vertex: no leg shows between samples
                hit = tree.ray_cast(Vector((P[i][0] + dx, P[i][1] + dy, top)), Vector((0, 0, -1)), 5.0)
                if hit[0] is not None:
                    h = max(h, hit[0].z + clear)
            need[i] = h
        rec.append((o, co, W, P, f, need, stack))
    # one drape surface for every layer of the garment (smoothed in xy, never below where cloth must lie), so an apron
    # stays over its dress; each layer then sits a little higher by rank, outer cloth faces over inner ones
    allxy = np.concatenate([r[3][r[4] > 0, :2] for r in rec])
    allneed = np.concatenate([r[5][r[4] > 0] for r in rec])
    kd = cKDTree(allxy)
    surf = allneed.copy()
    for _ in range(2):
        nb = kd.query_ball_point(allxy, r=0.055 * k)
        surf = np.maximum(allneed, np.array([surf[np.array(l)].mean() for l in nb]))
    pos = 0
    offs = []
    for r in rec:
        offs.append(pos)
        pos += int((r[4] > 0).sum())
    order = sorted(range(len(rec)), key=lambda j: LAYER_RANK.get(rec[j][0].name.split(".")[0], 1))
    below = None                         # BVH of the layers already draped (inner first)
    below_pts, below_tris = [], []
    for j in order:
        o, co, W, P, f, need, stack = rec[j]
        mv = np.nonzero(f > 0)[0]
        zb = surf[offs[j]:offs[j] + len(mv)]
        lift = 0.015 * k * (LAYER_RANK.get(o.name.split(".")[0], 1) - 1) + (0.01 * k if slot == "top" else 0.0)
        rP = np.hypot(P[:, 0], P[:, 1] - cx.cy)
        kdo = cKDTree(P[mv, :2])
        nbo = kdo.query_ball_point(P[mv, :2], r=0.012 * k)
        shell = np.array([max(0.0, rP[mv[j]] - float(rP[mv[np.array(l)]].min())) for j, l in enumerate(nbo)])
        D = P.copy()
        zt = zb + lift + stack[mv] + 0.6 * shell
        if below is not None:            # never under the inner layer's draped cloth
            for q, i in enumerate(mv):
                h = below.ray_cast(Vector((P[i][0], P[i][1], hz - 0.03 * k)), Vector((0, 0, -1)), 5.0)
                if h[0] is not None:
                    zt[q] = max(zt[q], h[0].z + 0.008 * k)
        D[mv, 2] = P[mv, 2] + (zt - P[mv, 2]) * f[mv]
        base_i = len(below_pts)
        below_pts += [Vector(tuple(v)) for v in D]
        for p_ in o.data.polygons:
            vs = list(p_.vertices)
            below_tris += [(base_i + vs[0], base_i + vs[t], base_i + vs[t + 1]) for t in range(1, len(vs) - 1)]
        below = BVHTree.FromPolygons(below_pts, below_tris)
        delta = np.zeros_like(co)
        names = [n for n in W if n in mats]
        for i in np.nonzero(np.abs(D[:, 2] - P[:, 2]) > 1e-5)[0]:
            M = np.zeros((3, 3))
            ws = 0.0
            for n in names:
                w = float(W[n][i])
                if w > 0:
                    M += w * mats[n][:3, :3]
                    ws += w
            if ws < 1e-6:
                continue
            delta[i] = np.linalg.solve(M / ws, D[i] - P[i])
        if not o.data.shape_keys:
            o.shape_key_add(name="Basis", from_mix=False)
        sk = o.shape_key_add(name=key, from_mix=False)
        sk.data.foreach_set("co", (co + delta).astype(np.float32).ravel())
        print(f"{key} shape {cx.pid}/{o.name}: {int((np.abs(delta).sum(1) > 1e-4).sum())} verts drape, floor {floor:.3f}")
    cc.rest_pose(cx.arm)
    bpy.context.view_layer.update()
    return True


def build(slot, pid, build_name, out=None):
    cx = Ctx(build_name)
    cx.pid = pid
    if build_name.endswith("_m") and (slot, pid) in MASC:
        obs, meta = MASC[(slot, pid)](cx)        # SPEC v25: designed masculine counterpart (same id, same roles)
    else:
        obs, meta = REGISTRY[slot][pid](cx)
    for o in obs:
        if o.parent != cx.arm:
            cc.parent_empty(o, cx.arm)
        arms = [m for m in o.modifiers if m.type == "ARMATURE"]
        for extra in arms[1:]:                  # body-copied shells + transfer_weights can stack two (double deform in previews)
            o.modifiers.remove(extra)
        if not arms:
            m = o.modifiers.new("Armature", "ARMATURE")
            m.object = cx.arm
        if "_smooth" in o.vertex_groups:
            o.vertex_groups.remove(o.vertex_groups["_smooth"])
        cc.tidy_weights(o)
        tm = o.modifiers.new("tri", "TRIANGULATE")
        tm.min_vertices = 5
        cc.apply_mods(o)
    if slot == "top":
        settle_layers(cx, obs)
        settle_layers(cx, obs)          # a second pass settles what the first one pushed (thin straps over a shoulder)
    drapes = bake_sit_shape(cx, obs, slot) if slot in ("top", "bottom") else False
    for o in obs:
        write_uvs(cx, o)
        paint(cx, o, ao=0.1 if pid == "hooded_cloak" and o.name in ("Top", "Mantle") else 0.32)
    path = out or out_path(slot, pid, build_name)
    export(path, cx.arm, obs)
    # mask zones are stored in glTF space (Y up): blender (x, y, z) -> (x, z, -y)
    zones = [[[p[0], p[2], -p[1], p[3]] for p in zone] for zone in cx.mask]
    if slot == "top" and "bottom" not in meta.get("replaces", []):
        # owner P34: a bottom's waistband / skirt top under a top's hem pokes through it when the spine twists. Everything of the
        # bottom more than ~4.5 cm above the hips is always under the top (every top's hem, or its inner shirt's, ends lower), so
        # it is hidden at runtime like the body mask (Wardrobe.apply). The top's own body mask hides the skin there too.
        zc_cov = float(cx.L["hips"][2]) + 0.045 * cx.k
        cx.cover = list(getattr(cx, "cover", [])) + [[(0, 0, -1, zc_cov)]]
    cover = [[[p[0], p[2], -p[1], p[3]] for p in zone] for zone in getattr(cx, "cover", [])]
    meta.update(slot=slot, id=pid, build=build_name, tris=cc.mesh_stats(obs), mask=zones, cover=cover,
                materials=sorted({m.name.split(".")[0] for o in obs for m in o.data.materials}))
    meta.setdefault("hides", [])
    meta["drapes"] = bool(drapes)
    os.makedirs(META, exist_ok=True)
    json.dump(meta, open(f"{META}/{build_name}_{slot}_{pid}.json", "w"), indent=1)
    bpy.ops.wm.save_as_mainfile(filepath=f"{cc.ROOT}/tools/charart/cache/w3_{build_name}_{pid}.blend", compress=True)
    print("wardrobe built", slot, pid, build_name, meta["tris"], "tris")


if __name__ == "__main__":
    args = sys.argv[1:]
    builds = [args[0]] if args and args[0] in BUILDS else (BUILDS if args and args[0] == "all" else ["slim"])
    if args and (args[0] in BUILDS or args[0] == "all"):
        args = args[1:]
    for b in builds:
        for slot, items in REGISTRY.items():
            for pid in items:
                if not args or pid in args:
                    try:
                        build(slot, pid, b)
                    except Exception:
                        import traceback
                        traceback.print_exc()
    if not args or any(a in REGISTRY["top"] for a in args):
        # owner P49 pre-check: no inner layer of a top may show through its outer layer on the builds just built
        import wardrobe_layer_test
        fails, _ = wardrobe_layer_test.run(builds, quiet=True)
        if fails:
            print(f"WARDROBE PRECHECK FAIL: {fails} layer poke-through(s), see LAYER lines above")
    cc.finish()
