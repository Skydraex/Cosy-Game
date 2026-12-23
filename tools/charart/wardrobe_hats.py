"""Wardrobe v3 hats: beanie and cap, lofted over the *measured* head + pressed-hair envelope.

The hair kit's <style>_hat.glb files press everything above the hat line onto the skull (hk_core.hat_plane_z). The old
hats sat above that line like lids. These are fitted to the largest radius of the head and of every _hat hair variant
of the build, and their rim sits 3 cm BELOW the hat line (brow line at the front), so no pressed hair or bare skin shows.

Run:   python tools/charart/wardrobe_hats.py <build|all> [beanie cap] [--audit]
Out:   assets/custom/characters/v2/hat/[<build>/]<id>.glb + cache/meta3/<build>_hat_<id>.json
--audit prints, for every hat GLB of the build, how many pressed-hair vertices stick out through it.
"""
import sys
import os
import json
import glob
import math
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import cc
import fit2
import wardrobe as W
from scipy.ndimage import gaussian_filter, maximum_filter

KIT = cc.OUT + "/v2/kits/hair"
AZ = np.arange(0, 360, 4.0)
EL = np.arange(-40, 91, 4.0)


def dirv(az, el):
    """az 0 = front (-Y), 90 = +X (character's left); el 90 = up."""
    a, e = np.radians(az), np.radians(el)
    return np.stack([np.sin(a) * np.cos(e), -np.cos(a) * np.cos(e), np.sin(e)], -1)


class HeadEnv:
    def __init__(self, build):
        self.build = build
        self.arm, self.body = fit2.open_body(build)
        co = cc.vcoords(self.body)
        b = self.arm.data.bones
        self.eye = np.array(b["LeftEye"].head_local)
        hv = co[co[:, 2] > self.eye[2] - 0.13]
        self.top = float(hv[:, 2].max())
        zb = self.eye[2] + 0.06
        sl = co[np.abs(co[:, 2] - zb) < 0.006]
        self.C = np.array([0.0, (sl[:, 1].min() + sl[:, 1].max()) / 2 + 0.01, self.eye[2] + 0.06])
        self.scale = (self.top - self.eye[2]) / 0.171
        self.head_pts = co[co[:, 2] > self.eye[2] - 0.10]
        self.hair = {}
        sub = "" if build == "slim" else build + "/"
        for f in sorted(glob.glob(f"{KIT}/{sub}*_hat.glb")):
            self.hair[os.path.basename(f)[:-8]] = self._load_points(f)
        self.R_head = self._grid(self.head_pts)
        # the Eye & Face kit head (on in the game since 84daf90) is a separate, slightly different skull: fit over both
        kit = f"{cc.OUT}/v2/kits/face/face_{build}.glb"
        if os.path.exists(kit):
            kp = self._load_points(kit)
            kp = kp[kp[:, 2] > self.eye[2] - 0.10]
            if len(kp):
                self.R_head = np.maximum(self.R_head, self._grid(kp))
        R = self.R_head.copy()
        for pts in self.hair.values():
            R = np.maximum(R, np.minimum(self._grid(self.line_filter(pts)), self.R_head + 0.013 * self.scale))
        R = maximum_filter(R, size=(3, 3), mode=("nearest", "wrap"))
        self.R = gaussian_filter(R, (1.2, 1.5), mode=("nearest", "wrap"))
        self.R = np.maximum(self.R, R - 0.001)

    def hat_plane_z(self, y):
        return self.C[2] + 0.022 * self.scale - (y - self.C[1]) * 0.17

    def line_filter(self, pts, below=0.03):
        """Hair points the hat has to cover: above (hat line - below)."""
        return pts[pts[:, 2] > self.hat_plane_z(pts[:, 1]) - below * self.scale]

    def _load_points(self, path):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        bpy.context.view_layer.update()
        pts = []
        for o in new:
            if o.type == "MESH":
                co = cc.vcoords(o)
                M = np.array(o.matrix_world)
                pts.append(co @ M[:3, :3].T + M[:3, 3])
        for o in new:
            bpy.data.objects.remove(o, do_unlink=True)
        return np.concatenate(pts) if pts else np.zeros((0, 3), np.float32)

    def _grid(self, pts):
        v = pts - self.C
        r = np.linalg.norm(v, axis=1)
        el = np.degrees(np.arcsin(np.clip(v[:, 2] / np.maximum(r, 1e-6), -1, 1)))
        az = np.degrees(np.arctan2(v[:, 0], -v[:, 1])) % 360
        i = np.clip(np.round((el - EL[0]) / 4).astype(int), 0, len(EL) - 1)
        j = np.round(az / 4).astype(int) % len(AZ)
        R = np.zeros((len(EL), len(AZ)), np.float32)
        np.maximum.at(R, (i, j), r)
        # fill empty bins from neighbours
        for _ in range(6):
            m = R == 0
            if not m.any():
                break
            R = np.where(m, maximum_filter(R, size=3, mode=("nearest", "wrap")), R)
        return R

    def radius(self, az, el):
        fi = np.clip((np.asarray(el, float) - EL[0]) / 4, 0, len(EL) - 1)
        fj = (np.asarray(az, float) % 360) / 4
        i0 = np.floor(fi).astype(int)
        j0 = np.floor(fj).astype(int) % len(AZ)
        i1 = np.minimum(i0 + 1, len(EL) - 1)
        j1 = (j0 + 1) % len(AZ)
        a, b = fi - np.floor(fi), fj - np.floor(fj)
        return (self.R[i0, j0] * (1 - a) * (1 - b) + self.R[i1, j0] * a * (1 - b) + self.R[i0, j1] * (1 - a) * b + self.R[i1, j1] * a * b)

    def rim_el(self, az, drop):
        """Elevation at which the envelope crosses the rim line (hat line - drop) for each azimuth."""
        out = np.zeros(len(az))
        for n, a in enumerate(az):
            els = np.linspace(-35, 60, 96)
            r = self.radius(np.full_like(els, a), els)
            p = self.C + dirv(np.full_like(els, a), els) * r[:, None]
            g = p[:, 2] - (self.hat_plane_z(p[:, 1]) - drop * self.scale)
            k = int(np.argmax(g > 0))
            out[n] = els[k]
        # smooth around the head
        for _ in range(3):
            out = (np.roll(out, 1) + 2 * out + np.roll(out, -1)) / 4
        return out


def dome(H, name, drop, clear, rows=15, n=56, profile=None):
    az = np.linspace(0, 360, n, endpoint=False)
    e0 = H.rim_el(az, drop)
    P = np.zeros((rows, n, 3))
    for i in range(rows):
        v = i / (rows - 1)
        el = e0 + (88.0 - e0) * v
        r = H.radius(az, el) + clear * H.scale + (profile(az, v) if profile else 0.0) * H.scale
        P[i] = H.C + dirv(az, el) * r[:, None]
    ob = W.grid(name, P, closed_u=True)
    # close the pole
    me = ob.data
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    ring = [bm.verts[(rows - 1) * n + j] for j in range(n)]
    top = bm.verts.new(tuple(np.mean([np.array(v.co) for v in ring], 0) + np.array([0, 0, 0.002])))
    for j in range(n):
        bm.faces.new((ring[j], ring[(j + 1) % n], top))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    W.face_outward(ob, H.C)
    ob["wr_n"] = n
    return ob, P, az, e0


def band_mats(ob, band_rows):
    """Rows of the dome below band_rows = secondary (straight border: assigned by grid row, not by height)."""
    me = ob.data
    n = int(ob["wr_n"])
    me.materials.clear()
    me.materials.append(cc.material("primary"))
    me.materials.append(cc.material("secondary"))
    idx = np.array([1 if (i // n) < band_rows else 0 for i in range(len(me.polygons))], np.int32)
    me.polygons.foreach_set("material_index", idx)
    me.update()


def sphere(loc, r, role, seg=14):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg // 2 + 1, radius=r, location=tuple(map(float, loc)))
    o = bpy.context.active_object
    W.one_mat(o, role)
    cc.shade_smooth(o)
    return o


def beanie(H):
    s = H.scale
    cuff = 0.05

    def prof(az, v):
        slouch = 0.012 * W.sm((v - 0.35) / 0.5) * (0.6 + 0.4 * np.cos(np.radians(az - 180)))   # a little soft volume up/back
        rib = 0.005 * (v < 0.27)
        return slouch + rib
    ob, P, az, e0 = dome(H, "Hat", drop=0.03, clear=0.003, profile=prof)
    zc = P[:, :, 2]
    rim_z = P[0, :, 2].mean()
    band_top = float(P[3, :, 2].mean())
    band_mats(ob, 4)
    W.thicken(ob, 0.006 * s, 0.002 * s)
    pom = sphere(P[-1].mean(0) + np.array([0, 0.004, 0.03 * s]), 0.036 * s, "secondary")
    return W.join([ob, pom], "Hat"), dict(label="Bobble Beanie", colours={"primary": "Knit", "secondary": "Cuff & bobble"},
                                           fabric={"primary": "fabric_knit", "secondary": "fabric_knit_rib"})


def cap(H):
    s = H.scale

    def prof(az, v):
        front = 0.5 + 0.5 * np.cos(np.radians(az))
        return 0.010 * front * np.sin(np.pi * np.clip(v, 0, 1)) + 0.003     # structured, slightly taller front panel
    ob, P, az, e0 = dome(H, "Hat", drop=0.03, clear=0.003, profile=prof)
    band_top = float(P[1, :, 2].mean())
    band_mats(ob, 1)
    W.thicken(ob, 0.005 * s, 0.0016 * s)
    # visor: starts on the rim line across the front +-62 deg, reaches 7.5 cm forward, dips a little
    cols, rows = 21, 7
    us = np.linspace(-1, 1, cols)
    V = np.zeros((rows, cols, 3))
    for j, u in enumerate(us):
        a = u * 62.0
        el = float(np.interp(a % 360, np.append(az, 360.0), np.append(e0, e0[0])))
        base = H.C + dirv(a, el) * (float(H.radius(a, el)) + 0.004 * s)
        out = np.array([math.sin(math.radians(a * 0.75)), -math.cos(math.radians(a * 0.75)), 0.0])
        reach = 0.085 * s * (1 - 0.55 * abs(u) ** 2.2)
        for i in range(rows):
            f = i / (rows - 1)
            p = base + out * reach * f
            p[2] += -0.016 * s * f ** 1.5 - 0.006 * s * (abs(u) ** 2) * f + 0.004 * s
            V[i, j] = p
    vis = W.grid("Visor", V)
    me = vis.data
    nn = np.zeros(len(me.polygons) * 3, np.float32)
    me.polygons.foreach_get("normal", nn)
    if nn.reshape(-1, 3)[:, 2].mean() < 0:
        me.flip_normals()
    W.one_mat(vis, "secondary")
    W.thicken(vis, 0.006 * s, 0.002 * s)
    btn = sphere(P[-1].mean(0) + np.array([0, 0, 0.004 * s]), 0.011 * s, "secondary", 10)
    return W.join([ob, vis, btn], "Hat"), dict(label="Brimmed Cap", colours={"primary": "Cap", "secondary": "Brim & band"},
                                                fabric={"primary": "fabric_canvas", "secondary": "fabric_canvas"})


def beret(H):
    s = H.scale

    def prof(az, v):
        side = 0.5 + 0.5 * np.cos(np.radians(az - 75))            # the soft fold leans to the wearer's left
        puff = np.sin(np.pi * np.clip(v, 0, 1) ** 0.62)            # widest a little above the band, flat on top
        return (0.022 + 0.026 * side) * puff * W.sm(v / 0.18) + 0.004
    ob, P, az, e0 = dome(H, "Hat", drop=0.022, clear=0.003, profile=prof)
    band_mats(ob, 2)
    W.thicken(ob, 0.005 * s, 0.0018 * s)
    tip = sphere(P[-1].mean(0) + np.array([0, 0, 0.004 * s]), 0.009 * s, "primary", 10)
    return W.join([ob, tip], "Hat"), dict(label="Painter's Beret", colours={"primary": "Felt", "secondary": "Band"},
                                           fabric={"primary": "fabric_felt", "secondary": "fabric_felt"})


def straw_hat(H):
    """Sun hat: a soft straight-sided crown over the pressed hair, a ribbon band, and a wide brim that droops a little."""
    s = H.scale
    # (hairkit, AD round 68: "floats, brim a flat disc at eye level") The sun hat sits DEEP and tilts back: its band follows
    # its own line, 2 cm above the brows at the front and down over the occiput at the back, instead of the beanie/cap
    # hat line; the crown hugs the pressed hair (low profile) and the brim curves down like a bell instead of a flat disc.
    line0 = H.hat_plane_z
    H.hat_plane_z = lambda y: H.C[2] + 0.010 * s - (y - H.C[1]) * 0.25

    def prof(az, v):
        return 0.007 * W.sm(v / 0.35) + 0.003
    try:
        ob, P, az, e0 = dome(H, "Hat", drop=0.025, clear=0.004, profile=prof)
    finally:
        H.hat_plane_z = line0
    band_mats(ob, 3)
    W.thicken(ob, 0.005 * s, 0.0016 * s)
    n = P.shape[1]
    rows = 9
    B = np.zeros((rows, n + 1, 3))
    rim = np.vstack([P[0], P[0][:1]])
    C = np.array([H.C[0], H.C[1], 0.0])
    for i in range(rows):
        f = i / (rows - 1)
        d = rim - C
        d[:, 2] = 0
        d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
        reach = 0.09 * s * f * (1.0 + 0.06 * np.sin(np.linspace(0, 2 * np.pi, n + 1) * 5))
        B[i] = rim + d * reach[:, None]
        B[i, :, 2] += -0.034 * s * f ** 1.5 + 0.004 * s * f      # bell-shaped droop all round (no flat disc)
    brim = W.grid("Brim", B[:, :-1, :].copy(), closed_u=True)
    me = brim.data
    nn = np.zeros(len(me.polygons) * 3, np.float32)
    me.polygons.foreach_get("normal", nn)
    if nn.reshape(-1, 3)[:, 2].mean() < 0:
        me.flip_normals()
    W.one_mat(brim, "primary")
    W.thicken(brim, 0.006 * s, 0.002 * s)
    bow = sphere(P[1][int(n * 0.23)] + np.array([0.0, 0.0, 0.0]) + (P[1][int(n * 0.23)] - H.C) * np.array([0.12, 0.12, 0]), 0.018 * s, "secondary", 12)
    return W.join([ob, brim, bow], "Hat"), dict(label="Straw Hat", colours={"primary": "Straw", "secondary": "Ribbon"},
                                                 fabric={"primary": "straw", "secondary": "ribbon"})


def _brim(H, P, reach_fn, droop_fn, name="Brim", role="primary", rows=9, thick=0.006):
    """Brim grid from the crown's lowest ring outwards; reach_fn(az_deg, f) / droop_fn(az_deg, f) in metres (x scale)."""
    s = H.scale
    n = P.shape[1]
    azd = np.linspace(0, 360, n, endpoint=False)
    rim = P[0]
    C = np.array([H.C[0], H.C[1], 0.0])
    d = rim - C
    d[:, 2] = 0
    d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
    B = np.zeros((rows, n, 3))
    for i in range(rows):
        f = i / (rows - 1)
        B[i] = rim + d * (reach_fn(azd, f) * s)[:, None]
        B[i, :, 2] += droop_fn(azd, f) * s
    brim = W.grid(name, B, closed_u=True)
    me = brim.data
    nn = np.zeros(len(me.polygons) * 3, np.float32)
    me.polygons.foreach_get("normal", nn)
    if nn.reshape(-1, 3)[:, 2].mean() < 0:
        me.flip_normals()
    W.one_mat(brim, role)
    W.thicken(brim, thick * s, 0.002 * s)
    return brim


def rain_hat(H):
    """Sou'wester: soft round crown, short brim at the front, long sloping brim at the back that keeps the rain off the neck."""
    s = H.scale

    def prof(az, v):
        return 0.012 * W.sm(v / 0.3) + 0.003
    ob, P, az, e0 = dome(H, "Hat", drop=0.028, clear=0.003, profile=prof)
    band_mats(ob, 2)
    W.thicken(ob, 0.005 * s, 0.0016 * s)
    back = lambda a: 0.5 - 0.5 * np.cos(np.radians(a))          # 0 at the front, 1 at the back
    brim = _brim(H, P, lambda a, f: f * (0.035 + 0.055 * back(a)), lambda a, f: -(0.008 + 0.05 * back(a)) * f ** 1.3)
    return W.join([ob, brim], "Hat"), dict(label="Rain Hat", colours={"primary": "Oilskin", "secondary": "Band"},
                                            fabric={"primary": "fabric_canvas", "secondary": "fabric_canvas"})


def witch_hat(H):
    """Floppy pointed hat: a band over the pressed hair, a tall cone that bends back at the tip, and a wide soft brim."""
    s = H.scale

    def prof(az, v):
        return 0.008 * W.sm(v / 0.3) + 0.003
    ob, P, az, e0 = dome(H, "Hat", drop=0.026, clear=0.004, profile=prof)
    band_mats(ob, 3)
    W.thicken(ob, 0.005 * s, 0.0016 * s)
    # cone from the ring 60 % up the dome to a tip 26 cm above it, bending back and to one side
    i0 = int(P.shape[0] * 0.55)
    base = P[i0]
    c0 = base.mean(0)
    rows = 16
    n = base.shape[0]
    Q = np.zeros((rows, n, 3))
    for i in range(rows):
        f = i / (rows - 1)
        shrink = (1 - f) ** 1.15
        bend = np.array([0.025 * s * f ** 2, 0.07 * s * f ** 2.2, 0.0])
        Q[i] = c0 + (base - c0) * shrink + np.array([0, 0, 0.26 * s * f]) + bend
        Q[i, :, 2] -= 0.05 * s * f ** 3
    cone = W.grid("Cone", Q, closed_u=True)
    W.face_outward(cone, c0 + np.array([0, 0, 0.08 * s]))
    W.one_mat(cone, "primary")
    W.thicken(cone, 0.004 * s, 0.0014 * s)
    tip = sphere(Q[-1].mean(0), 0.012 * s, "primary", 10)
    brim = _brim(H, P, lambda a, f: f * (0.11 + 0.01 * np.sin(np.radians(a) * 3)),
                 lambda a, f: -0.03 * f ** 1.8 + 0.01 * f * np.cos(np.radians(a)), rows=11)
    return W.join([ob, cone, tip, brim], "Hat"), dict(label="Pointed Hat", colours={"primary": "Felt", "secondary": "Band"},
                                                       fabric={"primary": "fabric_felt", "secondary": "fabric_cotton"})


HATS = {"beanie": beanie, "cap": cap, "beret": beret, "straw_hat": straw_hat, "rain_hat": rain_hat, "witch_hat": witch_hat}


def hat_uvs(H, ob):
    me = ob.data
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    uv = me.uv_layers.new(name="UVMap")
    co = cc.vcoords(ob).astype(np.float64)
    out = np.zeros((len(me.loops), 2), np.float32)
    for p in me.polygons:
        vs = co[list(p.vertices)] - H.C
        ang = np.arctan2(vs[:, 0], -vs[:, 1])
        a0 = ang[0]
        ang = (ang - a0 + np.pi) % (2 * np.pi) - np.pi
        li = list(p.loop_indices)
        out[li, 0] = (ang + a0) * 0.1 / W.TILE
        out[li, 1] = vs[:, 2] / W.TILE
    uv.data.foreach_set("uv", out.reshape(-1))
    W.add_macro_uv(ob, out)


def audit(H, ob, name):
    """Pressed hair that pokes through the hat: hair points above the hat's own rim whose radius exceeds the hat's."""
    co = cc.vcoords(ob)
    polys = [tuple(p.vertices) for p in ob.data.polygons]
    bvh = BVHTree.FromPolygons([Vector(c) for c in co], polys)
    res = {}
    C = Vector(H.C)
    for style, pts in H.hair.items():
        cand = H.line_filter(pts, below=-0.01)          # strictly above the hat line: must be hidden
        bad = 0
        bare = 0
        worst = 0.0
        for p in cand[::3]:
            d = Vector(p) - C
            r = d.length
            far = None
            # farthest hat surface along this ray
            org, dist = C, 0.0
            hit = bvh.ray_cast(org, d.normalized(), 0.6)
            while hit[0] is not None:
                far = dist + hit[3]
                dist = far + 0.0005
                hit = bvh.ray_cast(C + d.normalized() * dist, d.normalized(), 0.6)
            if far is None:
                bare += 1              # pressed hair the hat does not reach (shows as flat hair under the crown)
            elif r > far + 0.001:
                bad += 1
                worst = max(worst, r - far)
        res[style] = (bad * 3, bare * 3, round(worst * 1000, 1))
    tot = sum(v[0] for v in res.values())
    print(f"AUDIT {H.build} {name}: {tot} pressed-hair verts outside; per style (poking through, left bare under the crown, worst poke mm): {res}")
    return tot


def build(H, pid):
    ob, meta = HATS[pid](H)
    cc.rigid(ob, H.arm, "Head")
    tm = ob.modifiers.new("tri", "TRIANGULATE")
    tm.min_vertices = 5
    cc.apply_mods(ob)
    hat_uvs(H, ob)
    cc.shade_colors(ob, ao=0.3, grad=(0.92, 1.0), zr=(H.eye[2], H.top + 0.05))
    path = W.out_path("hat", pid, H.build)
    W.export(path, H.arm, [ob])
    bad = audit(H, ob, pid)
    meta.update(slot="hat", id=pid, build=H.build, tris=cc.mesh_stats([ob]), mask=[], hides=[], hair_out=bad,
                materials=sorted({m.name.split(".")[0] for m in ob.data.materials}))
    os.makedirs(W.META, exist_ok=True)
    json.dump(meta, open(f"{W.META}/{H.build}_hat_{pid}.json", "w"), indent=1)
    bpy.ops.wm.save_as_mainfile(filepath=f"{cc.ROOT}/tools/charart/cache/w3_{H.build}_{pid}.blend", compress=True)
    print("hat built", pid, H.build, meta["tris"], "tris")


def audit_existing(build):
    H = HeadEnv(build)
    sub = "" if build == "slim" else build + "/"
    for f in sorted(glob.glob(f"{cc.OUT}/v2/hat/{sub}*.glb")):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=f)
        new = [o for o in bpy.data.objects if o not in before]
        bpy.context.view_layer.update()
        ms = [o for o in new if o.type == "MESH"]
        for o in ms:
            o.data.transform(o.matrix_world)
        if ms:
            audit(H, ms[0] if len(ms) == 1 else cc.join(ms), os.path.basename(f)[:-4])
        for o in [o for o in bpy.data.objects if o not in before]:
            bpy.data.objects.remove(o, do_unlink=True)


if __name__ == "__main__":
    args = sys.argv[1:]
    do_audit = "--audit" in args
    args = [a for a in args if a != "--audit"]
    builds = W.BUILDS if args and args[0] == "all" else [args[0] if args and args[0] in W.BUILDS else "slim"]
    ids = [a for a in args if a in HATS]
    for b in builds:
        if do_audit:
            audit_existing(b)
            continue
        for pid in ids or list(HATS):
            try:
                build(HeadEnv(b), pid)
            except Exception:
                import traceback
                traceback.print_exc()
    cc.finish()
