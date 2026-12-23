"""Hearthvale housing kit — procedural storybook cottage pieces for bpy (Blender 4.2, headless).

All geometry is authored in GODOT space (x east, y up, z south = toward the viewer) in metres and
converted to Blender space (x, -z, y) right before export, so the glTF comes out exactly as written.

Colours live in a float vertex-colour attribute (linear RGB). UVs are in metres (box-projected per part, U along the grain for timber).
Each surface type has its own glTF material (hs_plaster, hs_timber, hs_wood, hs_floor, hs_stone, hs_roof, hs_thatch, hs_paint,
hs_door, hs_metal, hs_brass, hs_glass, hs_fire, hs_main); src/housing/house_kit.gd binds the stylised PBR texture sets from
assets/textures/ to them (tint-ready sets are multiplied by the room's plaster/roof colour).
"""
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix, Euler

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "custom", "housing")

# ------------------------------------------------------------------ shared dimensions (keep in sync with house_kit.gd)
U = 1.5            # grid unit
T = 0.30           # wall thickness (inward from the room boundary)
FLOOR_Y = 0.20     # walking surface
STONE_TOP = 0.85   # top of the mossy stone base
SILL_Y = 1.02      # top of the sill beam
PLATE_Y = 3.35     # bottom of the top plate
WALL_H = 3.60      # top of the walls
POST_W = 0.22
OPEN_W = U - POST_W          # doorway clear width (1.28)
ARCH_SPRING = 2.50           # doorway: where the round top starts
WIN_W = 0.72
WIN_SILL = 1.45
WIN_SPRING = 2.25
RIDGE = {3: 2.4, 5: 3.3, 10: 5.0}   # roof rise above the wall top
EAVE_O = 0.55      # eave overhang (sides)
GABLE_O = 0.38     # overhang at gable ends


# ------------------------------------------------------------------ colour helpers
def lin(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


COL = {
    "timber": "#8c5a36", "timber_dark": "#6e432a", "timber_light": "#b17a48",
    "plaster": "#f6ead2", "plaster_in": "#f8eedc",
    "stone": "#c2b4a0", "stone2": "#b0a394", "stone3": "#d2c4ac", "stone_lav": "#b4a9b2", "mortar": "#7a7066",
    "moss": "#8fb556", "moss2": "#a9c867", "moss_dark": "#6e9a45",
    "plank": "#c8915a", "plank2": "#b77f4c", "plank3": "#d6a068", "plank_gap": "#5a3a24",
    "shingle": "#e6e6e6", "ridge": "#bdbdbd",
    "thatch": "#dcb46a", "thatch2": "#c9a35a", "thatch3": "#e9c983", "thatch_dark": "#a98446",
    "glass": "#bfe3ef", "iron": "#4b4450", "brass": "#e6be5c", "glow": "#ffd98a",
    "flower_pink": "#ff8fb8", "flower_yellow": "#ffd75e", "flower_white": "#fff6ea", "flower_lav": "#b99cf2",
    "flower_red": "#ff7a6a", "leaf": "#6fae4a", "leaf2": "#88c25a", "soil": "#6a4429",
    "door": "#b5733f", "door2": "#a5683a", "door_dark": "#7c4a2a",
    "step": "#bdb2a4", "chimney_pot": "#c9744a",
    "rope": "#c9a46a", "stem": "#6f9a4a", "herb": "#7fb07a", "leaf_dark": "#4f8a46",
}


class Col(list):
    """Linear RGBA colour that remembers its palette key (used to pick the surface material)."""
    key = ""


def C(name, a=0.0):
    c = Col(lin(COL[name]) + [a])
    c.key = name
    return c


# palette key -> glTF material (surface type). Godot binds texture sets per material (src/housing/house_kit.gd).
KEYMAT = {
    "timber": "hs_timber", "timber_dark": "hs_timber", "timber_light": "hs_wood",
    "plaster": "hs_plaster", "plaster_in": "hs_plaster",
    "stone": "hs_stone", "stone2": "hs_stone", "stone3": "hs_stone", "stone_lav": "hs_stone", "mortar": "hs_stone", "step": "hs_stone",
    "plank": "hs_floor", "plank2": "hs_floor", "plank3": "hs_floor",
    "door": "hs_door", "door2": "hs_door", "door_dark": "hs_door",
    "iron": "hs_metal", "brass": "hs_brass",
    "thatch": "hs_thatch", "thatch2": "hs_thatch", "thatch3": "hs_thatch", "thatch_dark": "hs_thatch",
}
# textured materials get near-white vertex colour (texture carries the colour); keep this much of the palette hue
TEXTURED_KEEP = {"hs_timber": 0.0, "hs_wood": 0.0, "hs_plaster": 0.0, "hs_stone": 0.18, "hs_floor": 0.0, "hs_door": 0.12,
                 "hs_metal": 0.0, "hs_brass": 0.0, "hs_thatch": 0.0, "hs_roof": 0.0, "hs_paint": 0.0,
                 "hs_cloth": 1.0, "hs_rope": 0.0, "hs_copper": 0.0, "hs_pine": 0.0}


# ------------------------------------------------------------------ bmesh primitives (Godot space)
def _mat(loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    if not isinstance(scale, (tuple, list)):
        scale = (scale, scale, scale)
    return Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4() \
        @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))


def tx(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    bmesh.ops.transform(bm, matrix=_mat(loc, rot, scale), verts=bm.verts)
    return bm


# Low-poly budget switch (v0.2.2): build_kit sets this to 1 so every kit bevel is a single smooth-shaded chamfer.
# The decor/furniture scripts leave it at None (full bevels).
MAX_BEVEL_SEG = None


def bevel(bm, w, seg=2):
    if MAX_BEVEL_SEG is not None:
        seg = min(seg, MAX_BEVEL_SEG)
    if w > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=w, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
    return bm


def rbox(size, center=(0, 0, 0), bev=0.03, seg=2, rot=(0, 0, 0)):
    """Rounded box of full size (sx, sy, sz) centred at center."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    tx(bm, scale=size)
    if bev:
        bevel(bm, min(bev, min(size) * 0.45), seg)
    tx(bm, loc=center, rot=rot)
    return bm


def span_box(x0, x1, y0, y1, z0, z1, bev=0.03, seg=2):
    return rbox((x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), bev, seg)


def local_uv(bm, scale=1.0):
    """Box-project UVs (metres) in the bmesh's current frame with U along X where possible (grain along the part)."""
    uvl = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    bm.normal_update()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        pair = {0: (2, 1), 1: (0, 2), 2: (0, 1)}[ax]
        for lp in f.loops:
            co = lp.vert.co
            lp[uvl].uv = (co[pair[0]] * scale, co[pair[1]] * scale)
    return bm


def blob(center, radii, subdiv=2, noise=0.0, seed=0):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    rnd = random.Random(seed)
    if noise:
        for v in bm.verts:
            v.co *= 1.0 + rnd.uniform(-noise, noise)
    tx(bm, loc=center, scale=radii)
    return bm


def beam(p0, p1, w, h, bev=0.025, up=(0, 1, 0), sag=0.0, segs=1):
    """Rectangular timber between two points (w across, h in the `up` direction)."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    L = d.length
    bm = rbox((L, h, w), (0, 0, 0), bev, 2)
    local_uv(bm)
    if segs > 1 or sag:
        # bend: lower the middle by `sag`
        for v in bm.verts:
            t = v.co.x / L + 0.5
            v.co.y -= sag * math.sin(math.pi * t)
    xa = d.normalized()
    upv = Vector(up)
    za = xa.cross(upv)
    if za.length < 1e-4:
        za = xa.cross(Vector((0, 0, 1)))
    za.normalize()
    ya = za.cross(xa).normalized()
    m = Matrix((xa, ya, za)).transposed().to_4x4()
    m.translation = (p0 + p1) / 2
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def cyl(p0, p1, r0, r1=None, segs=10, cap=True):
    r1 = r0 if r1 is None else r1
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=segs, radius1=r0, radius2=r1, depth=d.length)
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    m = q.to_matrix().to_4x4()
    m.translation = (p0 + p1) / 2
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def tube(path, radii, segs=8, cap=True, flat=1.0, up=(0, 1, 0)):
    """Tube along a polyline; radii list or float; `flat` squashes the cross-section along `up`."""
    if not isinstance(radii, (list, tuple)):
        radii = [radii] * len(path)
    bm = bmesh.new()
    rings = []
    P = [Vector(p) for p in path]
    upv = Vector(up)
    for i, p in enumerate(P):
        if i == 0:
            t = P[1] - P[0]
        elif i == len(P) - 1:
            t = P[-1] - P[-2]
        else:
            t = P[i + 1] - P[i - 1]
        t.normalize()
        side = t.cross(upv)
        if side.length < 1e-4:
            side = t.cross(Vector((1, 0, 0)))
        side.normalize()
        u2 = side.cross(t).normalized()
        ring = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            off = side * math.cos(a) * radii[i] + u2 * math.sin(a) * radii[i] * flat
            ring.append(bm.verts.new(p + off))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(segs):
            a, b = rings[i][k], rings[i][(k + 1) % segs]
            c, d = rings[i + 1][(k + 1) % segs], rings[i + 1][k]
            bm.faces.new((a, b, c, d))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # UVs: U = length along the path (m), V = around the circumference (m)
    uvl = bm.loops.layers.uv.new("UVMap")
    L = [0.0]
    for i in range(1, len(P)):
        L.append(L[-1] + (P[i] - P[i - 1]).length)
    circ = 2 * math.pi * (sum(radii) / len(radii))
    idx = {}
    for i, ring in enumerate(rings):
        for kk, v in enumerate(ring):
            idx[v] = (i, kk)
    for f in bm.faces:
        ks = [idx[v][1] for v in f.verts]
        wrap = max(ks) - min(ks) > segs // 2
        for lp in f.loops:
            i, kk = idx[lp.vert]
            if wrap and kk < segs // 2:
                kk += segs
            lp[uvl].uv = (L[i], circ * kk / segs)
    return bm


def prism(poly, z0, z1):
    """Extrude a 2D polygon (x, y) list (CCW) between z0 and z1 (Godot z)."""
    bm = bmesh.new()
    f = [bm.verts.new((x, y, z0)) for x, y in poly]
    b = [bm.verts.new((x, y, z1)) for x, y in poly]
    n = len(poly)
    bm.faces.new(f)
    bm.faces.new(list(reversed(b)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((f[i], b[i], b[j], f[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def arch_pts(half_w, y_spring, n=12, y_bottom=None):
    """Round-topped opening outline from bottom-left, over the top, to bottom-right."""
    pts = []
    if y_bottom is not None:
        pts.append((-half_w, y_bottom))
    for i in range(n + 1):
        a = math.pi - math.pi * i / n
        pts.append((half_w * math.cos(a), y_spring + half_w * math.sin(a)))
    if y_bottom is not None:
        pts.append((half_w, y_bottom))
    return pts


def _resample(pts, n, closed):
    """Resample a polyline to n points evenly by length."""
    P = [Vector((p[0], p[1])) for p in pts]
    if closed:
        P = P + [P[0]]
    L = [0.0]
    for i in range(1, len(P)):
        L.append(L[-1] + (P[i] - P[i - 1]).length)
    tot = L[-1]
    out = []
    cnt = n if closed else n
    for k in range(cnt):
        s = tot * k / (n if closed else (n - 1))
        j = 1
        while j < len(L) - 1 and L[j] < s:
            j += 1
        seg = L[j] - L[j - 1]
        t = 0 if seg < 1e-9 else (s - L[j - 1]) / seg
        out.append(P[j - 1].lerp(P[j], t))
    return out


def panel_hole(outer, inner, z0, z1, closed, rings=3, bulge=0.0, n=48, bulge_dir=-1.0):
    """Panel between an outer outline and an inner (hole) outline, extruded z0..z1.
    Open outlines (doorway): both run left-bottom -> over the top -> right-bottom.
    `bulge` pushes the middle rings outward (toward -z) for a soft hand-plastered look."""
    O = _resample(outer, n, closed)
    I = _resample(inner, n, closed)
    bm = bmesh.new()

    def layer(z, sign):
        grid = []
        for r in range(rings + 1):
            t = r / rings
            row = []
            for k in range(n):
                p = I[k].lerp(O[k], t)
                b = bulge * math.sin(math.pi * t) * sign
                row.append(bm.verts.new((p.x, p.y, z + b)))
            grid.append(row)
        return grid

    F = layer(z0, bulge_dir)
    B = layer(z1, -bulge_dir)
    K = n if closed else n - 1
    for r in range(rings):
        for k in range(K):
            k2 = (k + 1) % n
            bm.faces.new((F[r][k], F[r][k2], F[r + 1][k2], F[r + 1][k]))
            bm.faces.new((B[r][k], B[r + 1][k], B[r + 1][k2], B[r][k2]))
    for k in range(K):   # reveal (inside the hole) + outer rim
        k2 = (k + 1) % n
        bm.faces.new((F[0][k], B[0][k], B[0][k2], F[0][k2]))
        bm.faces.new((F[rings][k], F[rings][k2], B[rings][k2], B[rings][k]))
    if not closed:       # close the two bottom ends
        for k in (0, n - 1):
            col = [F[r][k] for r in range(rings + 1)] + [B[r][k] for r in reversed(range(rings + 1))]
            bm.faces.new(col)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


# ------------------------------------------------------------------ piece builder
class Piece:
    """Accumulates primitives into one mesh with vertex colours + material slots."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.cl = self.bm.loops.layers.float_color.new("Color")
        self.uv = self.bm.loops.layers.uv.new("UVMap")   # texture UVs in metres (1 unit = 1 m)
        self.mats = []
        self.children = []   # (name, Piece)

    def add(self, src, col, mat=None, jitter=0.06, ao=None, seed=None, sharp=38.0, vary=None, uv=None, uv_off=(0.0, 0.0),
            uv_scale=1.0):
        """Merge bmesh `src` with colour `col`.
        mat: glTF material (default: from the colour's palette key, else hs_main).
        uv: "box" (metres, world box projection) | "long" (box projection, U along the part's longest axis = grain)
            | "src" (keep the src bmesh's own UVMap layer).
        jitter: random brightness per primitive; ao: (y0, y1, dark) darkens verts below y1;
        vary: per-vertex callback (co) -> multiplier."""
        if mat is None:
            mat = KEYMAT.get(getattr(col, "key", ""), "hs_main")
        if mat not in self.mats:
            self.mats.append(mat)
        mi = self.mats.index(mat)
        rnd = random.Random(seed if seed is not None else random.random())
        k = 1.0 + rnd.uniform(-jitter, jitter)
        if mat in TEXTURED_KEEP:
            keep = TEXTURED_KEEP[mat]
            if keep < 1.0:   # keep >= 1: vertex colour used as-is (fabrics coloured per piece)
                mx = max(col[0], col[1], col[2], 1e-4)
                col = [1.0 + (col[i] / mx - 1.0) * keep for i in range(3)] + [col[3]]
        if uv is None:
            uv = "src" if src.loops.layers.uv.get("UVMap") is not None else "box"
        src_uv = src.loops.layers.uv.get("UVMap") if uv == "src" else None
        ext = None
        if uv == "long" and src.verts:
            mn = Vector((min(v.co.x for v in src.verts), min(v.co.y for v in src.verts), min(v.co.z for v in src.verts)))
            mxv = Vector((max(v.co.x for v in src.verts), max(v.co.y for v in src.verts), max(v.co.z for v in src.verts)))
            ext = mxv - mn
        vmap = {}
        for v in src.verts:
            vmap[v] = self.bm.verts.new(v.co)
        newf = []
        for f in src.faces:
            try:
                nf = self.bm.faces.new([vmap[v] for v in f.verts])
            except ValueError:
                continue
            nf.material_index = mi
            nf.smooth = True
            newf.append((nf, f))
        for nf, f in newf:
            n = f.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            pair = {0: (2, 1), 1: (0, 2), 2: (0, 1)}[ax]
            if ext is not None:
                a, b = pair
                if ext[b] > ext[a]:
                    pair = (b, a)
            for lp, slp in zip(nf.loops, f.loops):
                co = lp.vert.co
                m = k
                if ao:
                    y0, y1, dark = ao
                    t = min(1.0, max(0.0, (co.y - y0) / max(1e-4, y1 - y0)))
                    m *= dark + (1.0 - dark) * t
                if vary:
                    m *= vary(co)
                lp[self.cl] = (col[0] * m, col[1] * m, col[2] * m, 1.0)
                if src_uv is not None:
                    lp[self.uv].uv = tuple(slp[src_uv].uv)
                else:
                    lp[self.uv].uv = (co[pair[0]] * uv_scale + uv_off[0], co[pair[1]] * uv_scale + uv_off[1])
        thr = math.radians(sharp)
        for nf, _ in newf:
            for e in nf.edges:
                if len(e.link_faces) == 2:
                    if e.link_faces[0].normal.angle(e.link_faces[1].normal, 0) > thr:
                        e.smooth = False
                elif len(e.link_faces) == 1:
                    e.smooth = False
        src.free()
        return self

    def child(self, name):
        p = Piece(name)
        self.children.append(p)
        return p


def _get_mat(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Color"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85
    if "_gloss" in name:            # wet / polished surfaces (cliff kit): Lookdev's toon path reads this roughness
        bsdf.inputs["Roughness"].default_value = 0.1
    if name == "hs_glass":
        bsdf.inputs["Roughness"].default_value = 0.15
        nt.links.new(attr.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 0.3
    return m


G2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # Godot -> Blender


def _to_object(p, parent=None):
    me = bpy.data.meshes.new(p.name)
    bmesh.ops.transform(p.bm, matrix=G2B, verts=p.bm.verts)
    p.bm.normal_update()
    p.bm.to_mesh(me)
    p.bm.free()
    for mn in p.mats:
        me.materials.append(_get_mat(mn))
    ob = bpy.data.objects.new(p.name, me)
    bpy.context.scene.collection.objects.link(ob)
    if parent:
        ob.parent = parent
    org = getattr(p, "origin", None)      # optional pivot (Godot space) for parts that turn, e.g. wheels
    if org is not None:
        ob_org = G2B @ Vector(org)
        me.transform(Matrix.Translation(-ob_org))
        ob.location = ob_org
    for c in p.children:
        _to_object(c, ob)
    return ob


def export(piece, filename):
    """Write a piece (+ children) to assets/custom/housing/<filename>.glb"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _to_object(piece)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, filename + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False, export_normals=True, export_apply=True,
                              export_yup=True, export_materials="EXPORT", use_selection=False)
    print("[hkit] wrote", path)
    return path
