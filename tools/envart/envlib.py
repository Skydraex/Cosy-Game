"""Hearthvale environment-art library (bpy 4.2 headless).

Storybook / semi-Disney modelling helpers: rounded bevelled shapes, organic blobs, swept tubes,
curved shingle/thatch roofs, timber-frame walls, clumpy canopies with proxy-sphere normals.

Conventions (Blender space; glTF export turns +Z into Godot +Y and Blender +Y into Godot -Z):
  * +Z up; the FRONT of a model (doors) faces Blender +Y  (== Godot -Z).
  * origin at base centre, metres. A KayKit character is ~2.4 m tall, so doors are ~3.0 m.
Each Asset collects bmesh parts per object name ("Body", "Canopy", ...) and material, merges
them into one multi-material mesh per object, bakes a soft painted vertex colour (per-part tint
jitter + ground AO) and exports a GLB.
"""
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix, Euler, noise

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ENV = os.path.join(ROOT, "assets", "custom", "environment")

# ---------------------------------------------------------------------------------- palette
# name: (hex colour, roughness, emission hex or None, emission strength)
# Material NAMES matter: Lookdev picks shaders from them (leaf/foliage/blossom -> foliage,
# stone/rock/cobble/moss -> stone with moss, water -> water; glow/star/crystal -> pulsing emission).
MATS = {
    # woods
    "wood": ("#B9824A", 0.8), "wood_light": ("#D3A262", 0.8), "wood_dark": ("#7A4A2B", 0.85),
    "wood_honey": ("#C98F52", 0.8), "wood_red": ("#a65a3c", 0.8), "wood_grey": ("#9c8f80", 0.85),
    "timber": ("#4E2F1E", 0.85), "plank": ("#D3A262", 0.8), "log_end": ("#eccb8e", 0.8), "log_ring": ("#c48f55", 0.8),
    # barks
    "bark": ("#86603f", 0.9), "bark_dark": ("#5f4330", 0.9), "bark_pine": ("#7a5640", 0.9), "bark_birch": ("#f1ece0", 0.85),
    "bark_birch_mark": ("#3e3632", 0.9), "bark_maple": ("#7b5038", 0.9), "bark_elder": ("#6a5a48", 0.9),
    "bark_star": ("#DDD6EA", 0.7), "bark_moss": ("#7f9a48", 0.95), "bark_willow": ("#7a6a4a", 0.9),
    # leaves (foliage shader)
    "leaf_birch": ("#A5C955", 0.9), "leaf_oak": ("#5C9C3A", 0.9), "leaf_maple": ("#B8432F", 0.9),
    "leaf_maple_b": ("#D9822F", 0.9), "leaf_elder": ("#3F7E55", 0.9), "leaf_star": ("#6a74e0", 0.6, "#5a4cff", 0.22),
    "leaf_bush": ("#5ea845", 0.9), "leaf_bush_dark": ("#3f8a45", 0.9), "leaf_willow": ("#9ccc5a", 0.9),
    "leaf_blossom": ("#F6B4B4", 0.9), "leaf_ivy": ("#4f9a40", 0.9), "leaf_hedge": ("#4c9a48", 0.9),
    "leafcard": ("#ffffff", 0.9), "leafcore_fir": ("#1F4A3A", 0.95), "leafcore_autumn": ("#7A4A1E", 0.95),
    "leafcore_willow": ("#44682E", 0.95), "leafcore": ("#2E5A3A", 0.95), "leafcore_birch": ("#4A6E33", 0.95),
    "leafcore_maple": ("#6E2E1E", 0.95), "leafcore_blossom": ("#E7A9A6", 0.95), "leafcore_star": ("#33307A", 0.95),
    "grass_tuft": ("#79AE48", 0.9), "rock_cliff": ("#B7A28C", 0.9), "m_plaster": ("#ffffff", 0.9), "m_roof": ("#ffffff", 0.8), "m_thatch": ("#ffffff", 0.95), "m_wood": ("#ffffff", 0.85),
    "m_stone": ("#ffffff", 0.9), "m_palette": ("#ffffff", 0.8), "m_glow": ("#ffe2a0", 0.3, "#ffbf5a", 0.6), "hs_roof": ("#ffffff", 0.85),
    # stones (stone shader adds moss on top)
    "stone": ("#A6957F", 0.9), "stone_warm": ("#C9B18A", 0.9), "stone_cool": ("#A6957F", 0.9),
    "stone_dark": ("#7d7a80", 0.9), "cobble": ("#A6957F", 0.9), "stone_path": ("#C9B18A", 0.9),
    "rock_copper": ("#a6907e", 0.9), "rock_iron": ("#8f97a3", 0.9), "rock_gold": ("#b8a184", 0.9),
    "rock_crystal": ("#a9a3c2", 0.9), "rock_starstone": ("#4b4470", 0.85),
    "moss": ("#7fa845", 0.95),
    # ores / gems
    "ore_copper": ("#e88a4a", 0.35), "ore_iron": ("#c3ccd6", 0.35), "ore_iron_rust": ("#b0644a", 0.6),
    "ore_gold": ("#ffcf4a", 0.25), "crystal_glow": ("#9fe8ff", 0.15, "#5fd0ff", 1.2),
    "crystal_pink_glow": ("#ffb8f0", 0.15, "#ff8ae6", 0.8), "starstone_glow": ("#d8c8ff", 0.1, "#a98aff", 3.0),
    "star_glow": ("#fff2b8", 0.2, "#ffe08a", 3.5),
    # building surfaces
    "plaster": ("#F0DFBE", 0.9), "plaster_pink": ("#E2A49C", 0.9), "plaster_yellow": ("#F2D38A", 0.9),
    "plaster_blue": ("#BCD3DE", 0.9), "plaster_green": ("#B7C79D", 0.9),
    "roof_teal": ("#3E7E86", 0.8), "roof_rose": ("#C9707A", 0.8), "roof_blue": ("#5B7FB0", 0.8),
    "roof_plum": ("#7C4C78", 0.8), "roof_moss": ("#6E8B4A", 0.8), "roof_moss_deep": ("#5C6B47", 0.8), "roof_terracotta": ("#C0603E", 0.8),
    "roof_slate": ("#55627A", 0.8), "thatch": ("#C7A057", 0.95), "thatch_dark": ("#b88c40", 0.95),
    "door_green": ("#7E9268", 0.8), "door_blue": ("#6A87B0", 0.8), "door_red": ("#D9483B", 0.8),
    "door_teal": ("#3E7E86", 0.8), "door_wood": ("#8a5a36", 0.8),
    "window_glow": ("#ffe2a0", 0.3, "#ffbf5a", 0.6), "glass": ("#bfe4f2", 0.2), "mirror": ("#cfe3ee", 0.05),
    "iron_black": ("#3F434D", 0.5), "brass": ("#C79B43", 0.35), "copper_metal": ("#C06E3B", 0.4),
    "lantern_glow": ("#fff0c0", 0.3, "#ffc060", 4.0), "fire_glow": ("#ffb050", 0.4, "#ff7a20", 5.0),
    "brick": ("#c8765a", 0.9), "fieldstone": ("#A6957F", 0.9), "stone_block": ("#B39C80", 0.85), "stone_cream": ("#E8D9B8", 0.7), "black_board": ("#2f3a36", 0.9), "chimney_pot": ("#b8603e", 0.85),
    # fabrics & paint
    "cloth_red": ("#e0584a", 0.9), "cloth_cream": ("#f8eed6", 0.9), "cloth_teal": ("#4aa6a0", 0.9),
    "cloth_yellow": ("#f2c64a", 0.9), "cloth_blue": ("#5a8ad8", 0.9), "cloth_pink": ("#ef8ab0", 0.9),
    "cloth_purple": ("#9a72c8", 0.9), "cloth_green": ("#6ab85a", 0.9), "burlap": ("#d9bb84", 0.95),
    "rope": ("#d6b47a", 0.9), "paper": ("#fbf3df", 0.9), "paint_white": ("#F0DFBE", 0.8),
    "sign_paint": ("#3f6a8a", 0.8), "gold_paint": ("#e8c050", 0.5),
    # flora & food
    "petal_pink": ("#ff9ac8", 0.9), "petal_yellow": ("#ffd84a", 0.9), "petal_white": ("#fffaf0", 0.9),
    "petal_blue": ("#7aa8ff", 0.9), "petal_purple": ("#b48aff", 0.9), "petal_red": ("#ff5a5a", 0.9),
    "petal_orange": ("#ffa040", 0.9), "flower_center": ("#ffcf3a", 0.9),
    "mush_red": ("#f0503e", 0.7), "mush_brown": ("#c58a55", 0.8), "mush_stem": ("#fff2dc", 0.8),
    "mush_spot": ("#fffaf0", 0.8), "mush_glow": ("#b8a0ff", 0.5, "#9a80ff", 1.5),
    "pumpkin": ("#ff9a34", 0.7), "pumpkin_stem": ("#7a8a3a", 0.8), "hay": ("#ecc866", 0.95),
    "apple": ("#e8443a", 0.5), "bread": ("#e0a860", 0.8), "soil": ("#8C6A48", 0.95),
    "water": ("#2E9BAA", 0.1), "water_fall": ("#6CD0C5", 0.1), "foam_white": ("#EAF7F2", 0.6), "snow": ("#ffffff", 0.9),
}

_mat_cache = {}


def _hex(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    # glTF base colour factor is linear
    return [((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c]


def material(name):
    if name in _mat_cache and _mat_cache[name].name in bpy.data.materials:
        return _mat_cache[name]
    spec = MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = _hex(spec[0]) + [1.0]
    b.inputs["Roughness"].default_value = spec[1]
    b.inputs["Specular IOR Level"].default_value = 0.3
    if name in ("ore_copper", "ore_iron", "ore_gold", "brass", "copper_metal", "iron_black"):
        b.inputs["Metallic"].default_value = 0.45
    if name == "glass":
        b.inputs["Alpha"].default_value = 0.32
        m.blend_method = "BLEND"
    if len(spec) > 2 and spec[2]:
        b.inputs["Emission Color"].default_value = _hex(spec[2]) + [1.0]
        b.inputs["Emission Strength"].default_value = spec[3]
    _mat_cache[name] = m
    return m


# ---------------------------------------------------------------------------------- scene
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mat_cache.clear()


def _rot(rot):
    return Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()


def xf(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    if not isinstance(scale, (tuple, list)):
        scale = (scale, scale, scale)
    m = Matrix.Translation(Vector(loc)) @ _rot(rot) @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def copy_bm(bm):
    me = bpy.data.meshes.new("tmp")
    bm.to_mesh(me)
    out = bmesh.new()
    out.from_mesh(me)
    bpy.data.meshes.remove(me)
    return out


def subsurf(bm, levels=1):
    """Catmull-Clark subdivision via a temporary modifier."""
    me = bpy.data.meshes.new("ss")
    bm.to_mesh(me)
    ob = bpy.data.objects.new("ss", me)
    bpy.context.scene.collection.objects.link(ob)
    mod = ob.modifiers.new("ss", "SUBSURF")
    mod.levels = levels
    mod.render_levels = levels
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me2 = ev.to_mesh()
    out = bmesh.new()
    out.from_mesh(me2)
    ev.to_mesh_clear()
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return out


def bevel(bm, w, seg=2, angle=None):
    edges = bm.edges[:]
    if angle is not None:
        edges = [e for e in edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(angle)]
    if w > 0 and edges:
        bmesh.ops.bevel(bm, geom=edges, offset=w, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
    return bm


def wobble(bm, amp=0.03, freq=0.8, seed=0):
    """Low-frequency hand-made wobble in world space."""
    off = Vector((seed * 13.1, seed * 7.3, seed * 3.7))
    for v in bm.verts:
        n = noise.noise_vector(v.co * freq + off)
        v.co += n * amp
    return bm


def lean(bm, kx=0.0, ky=0.0, z0=0.0):
    """Quadratic lean with height (leaning chimneys, bulging towers)."""
    for v in bm.verts:
        h = max(0.0, v.co.z - z0)
        v.co.x += kx * h * h
        v.co.y += ky * h * h
    return bm


# ---------------------------------------------------------------------------------- primitives
def rbox(sx, sy, sz, bev=0.05, seg=2, loc=(0, 0, 0), rot=(0, 0, 0), base=False):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    xf(bm, scale=(sx, sy, sz))
    if bev:
        if seg >= 2 and min(sx, sy, sz) < 0.2:
            seg = 1          # small parts: a single chamfer still catches the highlight, at a third of the cost
        bevel(bm, min(bev, min(sx, sy, sz) * 0.45), seg)
    if base:
        xf(bm, loc=(0, 0, sz / 2))
    xf(bm, loc=loc, rot=rot)
    return bm


def ico(r=1.0, sub=2, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    if not isinstance(scale, (tuple, list)):
        scale = (scale,) * 3
    xf(bm, scale=scale)
    xf(bm, loc=loc, rot=rot)
    return bm


def sphere(r=1.0, seg=16, rings=10, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    if not isinstance(scale, (tuple, list)):
        scale = (scale,) * 3
    xf(bm, scale=scale)
    xf(bm, loc=loc, rot=rot)
    return bm


def cyl(r1, r2, h, seg=16, loc=(0, 0, 0), rot=(0, 0, 0), bev=0.0, caps=True):
    """Cylinder/cone standing on loc (base at z=0 before rotation)."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=seg, radius1=r1, radius2=r2, depth=h)
    xf(bm, loc=(0, 0, h / 2))
    if bev:
        bevel(bm, bev, 2, angle=30)
    xf(bm, loc=loc, rot=rot)
    return bm


def torus(R, r, seg=24, sides=8, loc=(0, 0, 0), rot=(0, 0, 0), arc=360.0, scale=(1, 1, 1)):
    """Torus in XY plane (ring around Z). arc<360 makes an open arc starting at +X."""
    bm = bmesh.new()
    closed = arc >= 359.9
    n = seg if closed else seg + 1
    rings = []
    for i in range(n):
        a = math.radians(arc) * i / seg
        c = Vector((math.cos(a) * R, math.sin(a) * R, 0))
        out = Vector((math.cos(a), math.sin(a), 0))
        ring = []
        for j in range(sides):
            b = 2 * math.pi * j / sides
            p = c + out * math.cos(b) * r + Vector((0, 0, 1)) * math.sin(b) * r
            ring.append(bm.verts.new(p))
        rings.append(ring)
    for i in range(n if closed else n - 1):
        a, b = rings[i], rings[(i + 1) % n]
        for j in range(sides):
            bm.faces.new((a[j], a[(j + 1) % sides], b[(j + 1) % sides], b[j]))
    if not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if not isinstance(scale, (tuple, list)):
        scale = (scale,) * 3
    xf(bm, scale=scale)
    xf(bm, loc=loc, rot=rot)
    return bm


def tube(points, radii, sides=10, cap=True, twist=0.0, uv=False):
    """Sweep a circle along points (list of xyz) with per-point radius. Parallel-transport frames.
    uv=True writes locked cylindrical UVs in metres: U around (circumference), V along the tube (bark, logs, rope)."""
    pts = [Vector(p) for p in points]
    if not isinstance(radii, (list, tuple)):
        radii = [radii] * len(pts)
    bm = bmesh.new()
    rings = []
    prev_n = None
    for i, p in enumerate(pts):
        if i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        if prev_n is None:
            up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
            n = t.cross(up).normalized()
        else:
            n = (prev_n - t * prev_n.dot(t)).normalized()
        prev_n = n
        b = t.cross(n).normalized()
        ring = []
        for j in range(sides):
            a = 2 * math.pi * j / sides + twist * i
            ring.append(bm.verts.new(p + (n * math.cos(a) + b * math.sin(a)) * radii[i]))
        rings.append(ring)
    for i in range(len(rings) - 1):
        a, c = rings[i], rings[i + 1]
        for j in range(sides):
            bm.faces.new((a[j], a[(j + 1) % sides], c[(j + 1) % sides], c[j]))
    if uv:
        uvl = bm.loops.layers.uv.verify()
        bm.faces.layers.int.new("lockuv")
        acc = [0.0]
        for i in range(1, len(pts)):
            acc.append(acc[-1] + (pts[i] - pts[i - 1]).length)
        ring_of = {}
        for i, ring in enumerate(rings):
            for j, v in enumerate(ring):
                ring_of[v] = (i, j)
        rmean = sum(radii) / len(radii)
        circ = 2 * math.pi * max(rmean, 0.02)
        for f in bm.faces:
            js = [ring_of[l.vert][1] for l in f.loops]
            wrap = max(js) - min(js) > sides / 2
            for l in f.loops:
                i, j = ring_of[l.vert]
                if wrap and j < sides / 2:
                    j += sides
                l[uvl].uv = (j / sides * circ * 0.5, acc[i] * 0.5)   # x0.5: bigger, calmer bark plates
    if cap:
        if radii[0] > 1e-4:
            bm.faces.new(list(reversed(rings[0])))
        if radii[-1] > 1e-4:
            bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def curve_pts(p0, p1, bend=(0, 0, 0), n=8, noise_amp=0.0, seed=0):
    """Points from p0 to p1 bowed by `bend` at the middle (quadratic) plus optional noise."""
    p0, p1, bend = Vector(p0), Vector(p1), Vector(bend)
    out = []
    for i in range(n):
        t = i / (n - 1)
        p = p0.lerp(p1, t) + bend * 4 * t * (1 - t)
        if noise_amp and 0 < i < n - 1:
            p += noise.noise_vector(p * 0.7 + Vector((seed, seed * 2, 0))) * noise_amp
        out.append(p)
    return out


def prism(profile, depth, axis="y", center=True):
    """Extrude a 2D polygon. profile: list of (a, z) points CCW; axis 'y' -> profile in XZ, extruded along Y;
    axis 'x' -> profile in (Y, Z), extruded along X."""
    bm = bmesh.new()
    d0 = -depth / 2 if center else 0.0
    d1 = d0 + depth
    front, back = [], []
    for a, z in profile:
        if axis == "y":
            front.append(bm.verts.new((a, d0, z)))
            back.append(bm.verts.new((a, d1, z)))
        else:
            front.append(bm.verts.new((d0, a, z)))
            back.append(bm.verts.new((d1, a, z)))
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(profile)
    for i in range(n):
        bm.faces.new((front[i], back[i], back[(i + 1) % n], front[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def arch_profile(w, h, seg=10):
    """Door/window outline: rectangle with a round top, base at z=0, width w, total height h."""
    r = w / 2
    pts = [(-r, 0.0), (r, 0.0)]
    for i in range(seg + 1):
        a = math.pi * i / seg
        pts.append((math.cos(a) * r, h - r + math.sin(a) * r))
    return pts


def grid_slab(P, th, normals=None, close_u=False):
    """P: 2D list [i][j] of top points (i along u, j along v). Builds a slab of thickness th
    pushed along -normal (normals estimated if None)."""
    nu, nv = len(P), len(P[0])
    bm = bmesh.new()
    if normals is None:
        normals = []
        for i in range(nu):
            row = []
            for j in range(nv):
                du = P[min(i + 1, nu - 1)][j] - P[max(i - 1, 0)][j]
                dv = P[i][min(j + 1, nv - 1)] - P[i][max(j - 1, 0)]
                n = du.cross(dv)
                row.append(n.normalized() if n.length > 1e-8 else Vector((0, 0, 1)))
            normals.append(row)
    top = [[bm.verts.new(P[i][j]) for j in range(nv)] for i in range(nu)]
    bot = [[bm.verts.new(P[i][j] - normals[i][j] * th) for j in range(nv)] for i in range(nu)]
    for i in range(nu - 1):
        for j in range(nv - 1):
            bm.faces.new((top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1]))
            bm.faces.new((bot[i][j], bot[i][j + 1], bot[i + 1][j + 1], bot[i + 1][j]))
    for i in range(nu - 1):
        bm.faces.new((top[i][0], bot[i][0], bot[i + 1][0], top[i + 1][0]))
        bm.faces.new((top[i][nv - 1], top[i + 1][nv - 1], bot[i + 1][nv - 1], bot[i][nv - 1]))
    for j in range(nv - 1):
        bm.faces.new((top[0][j], top[0][j + 1], bot[0][j + 1], bot[0][j]))
        bm.faces.new((top[nu - 1][j], bot[nu - 1][j], bot[nu - 1][j + 1], top[nu - 1][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def merge(*bms):
    out = bmesh.new()
    me = bpy.data.meshes.new("m")
    for b in bms:
        b.to_mesh(me)
        out.from_mesh(me)
    bpy.data.meshes.remove(me)
    return out


# ---------------------------------------------------------------------------------- organic pieces
def blob(r, loc=(0, 0, 0), scale=(1, 1, 1), sub=2, amp=0.12, freq=1.6, seed=0, flat_bottom=None):
    bm = ico(1.0, sub)
    off = Vector((seed * 3.3, seed * 1.7, seed * 5.1))
    for v in bm.verts:
        d = v.co.normalized()
        v.co = d * (1.0 + amp * noise.noise(d * freq + off))
    s = scale if isinstance(scale, (tuple, list)) else (scale,) * 3
    xf(bm, scale=(r * s[0], r * s[1], r * s[2]))
    if flat_bottom is not None:
        for v in bm.verts:
            if v.co.z < flat_bottom:
                v.co.z = flat_bottom + (v.co.z - flat_bottom) * 0.15
    xf(bm, loc=loc)
    return bm


def boulder(r, loc=(0, 0, 0), scale=(1, 1, 0.75), seed=0, sub=3, amp=0.22, sink=0.25, facets=0.0):
    """Rounded storybook boulder: low-frequency lumps, flattened, sunk into the ground."""
    bm = ico(1.0, sub)
    off = Vector((seed * 2.1, seed * 4.7, seed * 1.3))
    for v in bm.verts:
        d = v.co.normalized()
        k = 1.0 + amp * noise.noise(d * 1.2 + off) + amp * 0.35 * noise.noise(d * 2.7 + off)
        if facets:
            # soft planar facets: snap toward a few planes for a chiselled-but-rounded read
            k -= facets * max(0.0, noise.noise(d * 3.1 + off))
        v.co = d * k
    s = scale if isinstance(scale, (tuple, list)) else (scale,) * 3
    xf(bm, scale=(r * s[0], r * s[1], r * s[2]))
    for v in bm.verts:
        if v.co.z < -r * s[2] * (1 - sink) * 0.6:
            v.co.z = -r * s[2] * (1 - sink) * 0.6 + (v.co.z + r * s[2] * (1 - sink) * 0.6) * 0.2
    xf(bm, loc=(loc[0], loc[1], loc[2] + r * s[2] * (1 - sink) * 0.6))
    return bm


def crystal(h, r, loc=(0, 0, 0), rot=(0, 0, 0), sides=6, tip=0.35):
    """Hexagonal crystal prism with a pointed tip, base at loc."""
    bm = bmesh.new()
    body_h = h * (1 - tip)
    rings = []
    for z, rr in ((-0.2 * r, r * 0.9), (0.0, r), (body_h, r * 0.92)):
        rings.append([bm.verts.new((math.cos(2 * math.pi * j / sides) * rr, math.sin(2 * math.pi * j / sides) * rr, z))
                      for j in range(sides)])
    apex = bm.verts.new((0, 0, h))
    for a, b in zip(rings, rings[1:]):
        for j in range(sides):
            bm.faces.new((a[j], a[(j + 1) % sides], b[(j + 1) % sides], b[j]))
    for j in range(sides):
        bm.faces.new((rings[-1][j], rings[-1][(j + 1) % sides], apex))
    bm.faces.new(list(reversed(rings[0])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    xf(bm, loc=loc, rot=rot)
    return bm


def flower(loc, petal_mat_unused=None, size=0.12, petals=5, tilt=(0, 0, 0)):
    """Returns (petals_bm, center_bm, stem_bm) for a simple stylised flower head at loc."""
    pb = bmesh.new()
    for i in range(petals):
        a = 2 * math.pi * i / petals
        p = sphere(size * 0.55, 6, 3, loc=(math.cos(a) * size * 0.6, math.sin(a) * size * 0.6, 0),
                   scale=(1.0, 0.65, 0.3), rot=(0, 0, math.degrees(a)))
        pb = merge(pb, p)
    c = sphere(size * 0.35, 6, 4, scale=(1, 1, 0.6))
    xf(pb, rot=tilt, loc=loc)
    xf(c, rot=tilt, loc=(loc[0], loc[1], loc[2] + size * 0.08))
    stem = tube([(loc[0], loc[1], 0), (loc[0] + 0.01, loc[1], loc[2] * 0.5), loc], size * 0.12, sides=5, cap=False)
    return pb, c, stem


# ---------------------------------------------------------------------------------- canopy
def canopy(center, radii, n=14, blob_r=(0.45, 0.7), sub=2, seed=0, amp=0.18, shell=0.75, flat_bottom=0.35,
           proxy_blend=0.85):
    """Clumpy canopy of overlapping blobs on an ellipsoid shell. Returns (bm, proxy) where proxy is
    (center, radii) for proxy-normal transfer."""
    rnd = random.Random(seed)
    cx, cy, cz = center
    rx, ry, rz = radii
    out = bmesh.new()
    me = bpy.data.meshes.new("c")
    # fibonacci-ish distribution on the upper ~80% of an ellipsoid
    for i in range(n):
        k = (i + 0.5) / n
        z = 1 - 2 * k * (1 - flat_bottom * 0.5)
        z = max(-0.6, min(1.0, z))
        rr = math.sqrt(max(0.0, 1 - z * z))
        a = i * 2.39996 + rnd.uniform(-0.3, 0.3)
        d = Vector((math.cos(a) * rr, math.sin(a) * rr, z))
        sh = rnd.uniform(shell, 1.0)
        pos = Vector((cx + d.x * rx * sh, cy + d.y * ry * sh, cz + d.z * rz * sh))
        br = rnd.uniform(*blob_r) * min(rx, ry, rz) * (1.0 if z > -0.2 else 0.85)
        b = blob(br, loc=pos, sub=sub, amp=amp, freq=1.8, seed=seed * 31 + i,
                 scale=(1, 1, rnd.uniform(0.8, 0.95)))
        b.to_mesh(me)
        out.from_mesh(me)
    # core blob fills gaps
    core = blob(1.0, loc=center, scale=(rx * 0.8, ry * 0.8, rz * 0.75), sub=sub, amp=0.1, seed=seed + 99)
    core.to_mesh(me)
    out.from_mesh(me)
    bpy.data.meshes.remove(me)
    return out, (Vector(center), Vector(radii), proxy_blend)


# ---------------------------------------------------------------------------------- roofs
def roof_surface(w, d, h, overhang=0.5, sag=0.18, bow=0.38, kick=0.4, flare=0.14):
    """Returns f(u, v, side) -> Vector for a storybook gable roof. Ridge along X at height h above
    the eave line (z=0 at wall top). u in [-1,1] along ridge, v in [0,1] ridge->eave, side +-1 (Y)."""
    hw = w / 2 + overhang
    hd = d / 2 + overhang

    def f(u, v, side):
        x = u * hw * (1 + flare * v * v * 0.5)
        y = side * v * hd
        z = h * (1 - v) - bow * math.sin(math.pi * v) + kick * v ** 4
        z -= sag * (1 - u * u) * (1 - 0.6 * v)
        z -= (overhang / max(hd, 0.01)) * h * 0.0
        # gentle upturn at the gable ends
        z += 0.12 * abs(u) ** 6
        return Vector((x, y, z))
    return f


def shingle_roof(w, d, h, overhang=0.5, rows=9, th=0.1, scallop=0.12, tabs=None, seed=0, **kw):
    """Curved gable roof made of overlapping scalloped shingle rows. Returns (shingles_bm, ridge_points).
    Placed with eave line at z=0; translate up to the wall top."""
    f = roof_surface(w, d, h, overhang, **kw)
    rnd = random.Random(seed)
    nu = 48
    tabs = tabs or max(6, int(w * 2.2))
    out = bmesh.new()
    me = bpy.data.meshes.new("r")
    for side in (-1, 1):
        for r in range(rows):
            v0 = max(0.0, r / rows - 0.02)
            v1 = min(1.0, (r + 1) / rows + 0.06)
            P = []
            phase = rnd.uniform(0, 1) if r % 2 else 0.5
            for i in range(nu + 1):
                u = -1 + 2 * i / nu
                tabpos = (u * 0.5 + 0.5) * tabs + phase
                sc = scallop * (1 - abs(math.cos(math.pi * tabpos)) ** 0.6)  # rounded tabs
                col = []
                for j, v in enumerate((v0, (v0 + v1) * 0.5, v1)):
                    vv = v + (sc / max(d, 1) * 2.0 if j == 2 else 0.0)
                    p = f(u, min(vv, 1.03), side)
                    # rows stand proud towards their lower edge
                    lift = 0.03 + 0.05 * (j / 2)
                    p.z += lift
                    col.append(p)
                if side < 0:
                    col = col
                P.append(col)
            if side < 0:
                P = list(reversed(P))
            slab = grid_slab(P, th)
            slab.to_mesh(me)
            out.from_mesh(me)
    bpy.data.meshes.remove(me)
    ridge = [f(-1 + 2 * i / 16, 0.0, 1) + Vector((0, 0, 0.08)) for i in range(17)]
    return out, ridge


def thatch_roof(w, d, h, overhang=0.6, th=0.45, seed=0, **kw):
    """Thick rounded thatch: a single soft slab per side, subdivided and lumpy."""
    f = roof_surface(w, d, h, overhang, **kw)
    out = bmesh.new()
    me = bpy.data.meshes.new("t")
    for side in (-1, 1):
        P = []
        for i in range(25):
            u = -1 + 2 * i / 24
            col = []
            for j in range(9):
                v = j / 8 * 1.02
                p = f(u, v, side)
                p.z += th * 0.6
                col.append(p)
            P.append(col)
        if side < 0:
            P = list(reversed(P))
        s = grid_slab(P, th)
        s.to_mesh(me)
        out.from_mesh(me)
    bpy.data.meshes.remove(me)
    out = subsurf(out, 1)
    wobble(out, 0.06, 1.3, seed)
    ridge = [f(-1 + 2 * i / 16, 0.0, 1) + Vector((0, 0, th * 0.6)) for i in range(17)]
    return out, ridge


# ---------------------------------------------------------------------------------- UVs
def box_uv(bm, scale=1.0, seed=None):
    """Box-projected UVs in metres (1 UV unit = 1 m) unless the part already has UVs.
    The part's longest bounding-box axis becomes U wherever possible, so wood grain / plank / shingle
    rows run along the piece. A random per-part offset keeps neighbouring pieces from repeating."""
    if bm.faces.layers.int.get("lockuv") is not None:
        return
    fl = bm.faces.layers.float.get("uvscale")
    if fl is not None and bm.faces:
        bm.faces.ensure_lookup_table()
        scale = bm.faces[0][fl]
    uv = bm.loops.layers.uv.verify()
    if not bm.verts:
        return
    xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]; zs = [v.co.z for v in bm.verts]
    ext = [max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)]
    long_ax = ext.index(max(ext))
    rnd = random.Random(hash((round(sum(xs), 3), round(sum(zs), 3))) if seed is None else seed)
    ou, ov = rnd.random() * 4.0, rnd.random() * 4.0
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        plane = [i for i in range(3) if i != ax]       # the two axes we project onto
        if long_ax in plane:
            ua = long_ax
            va = plane[0] if plane[1] == long_ax else plane[1]
        else:
            # end grain / top faces of vertical pieces: keep Z as V where possible
            ua, va = plane[0], plane[1]
        for l in f.loops:
            co = l.vert.co
            l[uv].uv = (co[ua] * scale + ou, co[va] * scale + ov)


def unit(bm, s=0.25):
    """Mark a part as a geometric unit (one stone / brick / shingle): its UVs get scaled down so it shows the
    surface of ONE texture unit instead of a whole repeating pattern (avoids 'double detail')."""
    fl = bm.faces.layers.float.new("uvscale")
    for f in bm.faces:
        f[fl] = s
    return bm


# ---------------------------------------------------------------------------------- asset
# ENV_BRIEF §2.3 (binding sizes vs the 1.86 m player): fences ~1.0 m, railing ~1.1 m, bollard ~0.87 m, mailbox ~1.25 m,
# street lamp ~4.3 m, lantern post ~2.6 m.
# ---------------------------------------------------------------------------------- building material merge (perf v0.2.1)
# Each GLB material is one draw call per mesh. Buildings had 20-35. At export, parts are regrouped into <= 8 shared materials;
# the authored colour moves into the vertex colour, and Lookdev normalises each group's texture to a neutral mean so
# colour x texture-detail matches the old per-material look. Group names are mapped in src/lookdev/lookdev.gd MAT_TEXTURES.
GROUP_ROOF = {"roof_blue": "#8C9DB8", "roof_plum": "#9C7488", "roof_slate": "#7E8696", "roof_moss": "#8B9A6C", "roof_moss_deep": "#6E7A58",
              "roof_rose": "#C9707A", "roof_teal": "#5E8E92", "roof_terracotta": "#C2765A"}


def merge_group(m):
    if m.startswith("plaster"):
        return "m_plaster"
    if m.startswith("roof") or m == "hs_roof":
        return "m_roof"
    if m.startswith("thatch") or m == "hay":
        return "m_thatch"
    if m.startswith("wood") or m in ("timber", "plank", "log_end") or m.startswith("door") or m.startswith("bark"):
        return "m_wood"
    if m.startswith("stone") or m in ("fieldstone", "cobble", "rock_cliff"):
        return "m_stone"
    if m == "brick":
        return "brick"
    if "glow" in m:
        return "m_glow"
    if m in ("leafcard", "glass", "mirror", "water"):
        return m
    return "m_palette"


FOLD = [("water", "m_palette"), ("mirror", "glass"), ("brick", "m_stone"), ("m_thatch", "m_roof"), ("m_glow", "m_palette")]


_SETMEAN = {}
_LOOKDEV_TABLE = None


def _set_mean(name):
    """Linear mean albedo of a library texture set (None if missing). From tools/envart/texmeans.json (system python + PIL
    writes it: bpy's python has no PIL). Regenerate after Materials changes a set."""
    global _SETMEAN
    if not _SETMEAN:
        import json
        _SETMEAN = json.load(open(os.path.join(os.path.dirname(__file__), "texmeans.json")))
    return _SETMEAN.get(name)


def _set_tint_ready(name):
    try:
        import json
        return bool(json.load(open(os.path.join(ROOT, "assets", "textures", name, name + ".json"))).get("tint_ready", False))
    except Exception:
        return False


def _lookdev_rows():
    """MAT_TEXTURES and ROOF_TINTS parsed from src/lookdev/lookdev.gd (single source of truth for the old per-material look)."""
    global _LOOKDEV_TABLE
    if _LOOKDEV_TABLE is None:
        import re
        txt = open(os.path.join(ROOT, "src", "lookdev", "lookdev.gd")).read()
        body = txt[txt.index("const MAT_TEXTURES := ["):txt.index("]\n\n", txt.index("const MAT_TEXTURES := ["))]
        rows = []
        for m in re.finditer(r'\["([a-z_]+)", \[([^\]]*)\], ([a-z0-9.]+)\]', body):
            cands = re.findall(r'"([a-z_]+)"', m.group(2))
            t = m.group(3)
            rows.append((m.group(1), cands, True if t == "true" else (False if t == "false" else float(t))))
        rt = dict(re.findall(r'"(roof[a-z_]*)": "(#[0-9A-Fa-f]{6})"', txt[txt.index("const ROOF_TINTS"):txt.index("}", txt.index("const ROOF_TINTS"))]))
        _LOOKDEV_TABLE = (rows, rt)
    return _LOOKDEV_TABLE


def old_look(m):
    """Linear mean colour a material had in Godot before the merge: Lookdev's set lookup x tint rule (see _texture_for_material)."""
    col = _hex(GROUP_ROOF.get(m, MATS[m][0])) if (m in MATS or m in GROUP_ROOF) else [1.0, 1.0, 1.0]
    rows, roof_tints = _lookdev_rows()
    set_name, tint = None, None
    if _set_mean(m) is not None and m not in ("roof_slate", "fieldstone") and not m.startswith("plaster"):
        set_name, tint = m, _set_tint_ready(m)
    else:
        for key, cands, t in rows:
            if key.startswith("m_"):
                continue
            if key in m:
                for c in cands:
                    if _set_mean(c) is not None:
                        set_name = c
                        tint = True if _set_tint_ready(c) else (t if isinstance(t, float) else False)
                        break
                break
    if set_name is None:
        return col
    if tint is True and m in roof_tints:
        col = _hex(roof_tints[m])
    if tint is True:
        c = col
    elif isinstance(tint, float):
        c = [x + (1 - x) * tint for x in col]
    else:
        c = [1.0, 1.0, 1.0]
    mean = _set_mean(set_name)
    out = [c[i] * mean[i] for i in range(3)]
    if set_name == "fieldstone":
        out = [out[0] * 1.10, out[1], out[2] * 0.84]
        lum = 0.299 * out[0] + 0.587 * out[1] + 0.114 * out[2]
        out = [lum + (x - lum) * 0.7 for x in out]
    return out


def merge_parts(parts, limit=8):
    used = {merge_group(m) for plist in parts.values() for _, m, _ in plist}
    fold = {}
    for a, b in FOLD:
        if len(used) <= limit:
            break
        if a in used:
            used.discard(a)
            used.add(b)
            fold[a] = b
    for obj, plist in parts.items():
        out = []
        for bm, m, tint in plist:
            g = merge_group(m)
            g = fold.get(g, g)
            if g in ("leafcard", "glass", "mirror", "water") or g == m:
                out.append((bm, g, tint))
                continue
            c = old_look(m) if g != "m_glow" else _hex(MATS[m][0]) if m in MATS else [1, 1, 1]
            t = tint if tint is not None else (1.0, 1.0, 1.0)
            out.append((bm, g, (t[0] * c[0], t[1] * c[1], t[2] * c[2])))
        parts[obj] = out
    return used


RESIZE = {"fence": 0.74, "fence_picket": 0.8, "fence_gate": 0.72, "fence_post": 0.74, "iron_railing": 0.82,
          "stone_bollard": 0.72, "mailbox": 0.75, "lamp_post": 1.2, "lantern_post": 1.6, "hearth_shrine": 1.6}


# ---------------------------------------------------------------------------------- doors (owner P48)
# Every door registers a frame volume. At export, geometry that is not part of the door (plinths, timber plates, studs, ivy,
# flower boxes, wall bulges...) is cut out of that volume and the cut ends are capped, so nothing crosses a door. Open doors use a
# volume that goes through the wall (with a recess behind them). Door triangles carry UV2 = (1, 1) ("DoorMask") and each volume is
# exported as an empty "DoorVolume_<i>_<closed|open>" (unit cube -1..1), so tests/envart_door_check.gd can verify the GLBs.
class door_scope:
    """with door_scope(a): ...  -> every part added inside the block belongs to the door (never clipped, flagged in UV2)."""
    def __init__(self, a):
        self.a = a

    def __enter__(self):
        self.before = {o: len(l) for o, l in self.a.parts.items()}
        return self

    def __exit__(self, *exc):
        for o, l in self.a.parts.items():
            if o == "__doorvol__":
                continue
            for bm, _, _ in l[self.before.get(o, 0):]:
                self.a._doorparts.add(id(bm))
        return False


def add_door_volume(a, M, x0, x1, y0, y1, z0, z1, kind="closed"):
    """Box in the door's wall frame M (x along the wall, +y out of the wall, z up). Stored as a 4-vertex probe part so
    later whole-asset transforms (rotate_all, lean, resize) move it with the building."""
    bm = bmesh.new()
    for p in ((x0, y0, z0), (x1, y0, z0), (x0, y1, z0), (x0, y0, z1)):
        bm.verts.new(M @ Vector(p))
    a.parts.setdefault("__doorvol__", []).append((bm, kind, None))


def _on(v, axis, val, eps=2e-4):
    return abs(v.co[axis] - val) < eps


def clip_box(bm, eps=1e-4):
    """Remove the part of bm inside the unit cube (0..1)^3 (bm already in cube space). Caps cut ends on every cube plane.
    Returns True if anything was removed."""
    if not bm.verts:
        return False
    lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
    hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
    if any(hi[i] <= eps or lo[i] >= 1 - eps for i in range(3)):
        return False
    for axis in range(3):
        for val in (0.0, 1.0):
            if lo[axis] < val < hi[axis]:
                no = Vector((0, 0, 0))
                no[axis] = 1.0
                co = Vector((0.5, 0.5, 0.5))
                co[axis] = val
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=co, plane_no=no)
    inside = []
    for f in bm.faces:
        c = f.calc_center_median()
        if all(eps < c[i] < 1 - eps for i in range(3)):
            inside.append(f)
    if not inside:
        return False
    bmesh.ops.delete(bm, geom=inside, context="FACES")
    # caps: per cube plane, close the boundary loop lying on it (adding the missing edges along cube edges) and fill
    for axis in range(3):
        for val in (0.0, 1.0):
            bnd = [e for e in bm.edges if e.is_boundary and _on(e.verts[0], axis, val) and _on(e.verts[1], axis, val)]
            vs = {v for e in bnd for v in e.verts}
            # boundary verts on this plane with only one boundary edge on the plane = open ends, joined along cube edges
            ends = [v for v in vs if sum(1 for e in v.link_edges if e in bnd) == 1]
            for other in range(3):
                if other == axis:
                    continue
                for oval in (0.0, 1.0):
                    pts = [v for v in ends if _on(v, other, oval)]
                    if len(pts) < 2:
                        continue
                    third = 3 - axis - other
                    pts.sort(key=lambda v: v.co[third])
                    for k in range(0, len(pts) - 1, 2):
                        if bm.edges.get((pts[k], pts[k + 1])) is None:
                            bnd.append(bm.edges.new((pts[k], pts[k + 1])))
            if bnd:
                try:
                    res = bmesh.ops.holes_fill(bm, edges=bnd, sides=0)
                    if res.get("faces"):
                        bmesh.ops.recalc_face_normals(bm, faces=res["faces"])
                except Exception:
                    pass
    return True


class Asset:
    def __init__(self, name, seed=0):
        self.name = name
        self.parts = {}            # obj -> list of (bm, mat, tint)
        self.proxy = {}            # obj -> (center, radii, blend)
        self.rnd = random.Random(seed)
        self.ao_height = 0.6
        self.tint_jitter = 0.06
        self.origins = {}          # obj -> origin (object location; mesh is stored relative)
        self._doorparts = set()    # id(bm) of parts that belong to a door (never clipped)
        self._doorvols = []        # [(Matrix unit-cube -> asset space, kind)] filled at export

    def add(self, bm, mat, obj="Body", sharp=40, smooth=True, tint=None):
        if tint is None:
            j = self.tint_jitter
            t = 1.0 + self.rnd.uniform(-j, j)
            h = self.rnd.uniform(-j, j) * 0.5
            tint = (t * (1 + h), t, t * (1 - h))
        for f in bm.faces:
            f.smooth = smooth
        if sharp is not None and smooth:
            for e in bm.edges:
                if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(sharp):
                    e.smooth = False
        self.parts.setdefault(obj, []).append((bm, mat, tint))
        return bm

    def set_proxy(self, obj, proxy):
        self.proxy[obj] = proxy

    def set_origin(self, obj, origin):
        self.origins[obj] = Vector(origin)

    def build(self):
        objs = []
        for oname, plist in self.parts.items():
            mats = []
            for _, m, _ in plist:
                if m not in mats:
                    mats.append(m)
            big = bmesh.new()
            tmp = bpy.data.meshes.new("tmp")
            col_layer_vals = []
            door_ranges = []
            for bm, m, tint in plist:
                idx = mats.index(m)
                for f in bm.faces:
                    f.material_index = idx
                box_uv(bm)
                bm.to_mesh(tmp)
                before = len(big.verts)
                big.from_mesh(tmp)
                col_layer_vals.append((before, len(big.verts), tint))
                if id(bm) in self._doorparts:
                    door_ranges.append((before, len(big.verts)))
            bpy.data.meshes.remove(tmp)
            me = bpy.data.meshes.new(oname)
            big.to_mesh(me)
            big.free()
            for m in mats:
                me.materials.append(material(m))
            # vertex colours: per-part painted tint * ground AO (* canopy inner darkening)
            ca = me.color_attributes.new("Col", "BYTE_COLOR", "POINT")
            proxy = self.proxy.get(oname)
            vals = [1.0] * (len(me.vertices) * 4)
            for (a, b, tint) in col_layer_vals:
                for vi in range(a, b):
                    co = me.vertices[vi].co
                    ao = 0.72 + 0.28 * min(1.0, max(0.0, co.z / self.ao_height)) if self.ao_height > 0 else 1.0
                    if proxy:
                        c, r, _ = proxy
                        rel = Vector(((co.x - c.x) / r.x, (co.y - c.y) / r.y, (co.z - c.z) / r.z))
                        ao *= 0.78 + 0.22 * min(1.0, rel.length ** 2)
                        ao *= 0.9 + 0.1 * max(0.0, min(1.0, rel.z * 0.5 + 0.5))
                    vals[vi * 4:vi * 4 + 4] = [min(1.0, tint[0] * ao), min(1.0, tint[1] * ao), min(1.0, tint[2] * ao), 1.0]
            ca.data.foreach_set("color", vals)
            me.color_attributes.active_color = ca
            if self._doorvols:
                uvm = me.uv_layers.new(name="DoorMask")
                isdoor = bytearray(len(me.vertices))
                for (a0, b0) in door_ranges:
                    isdoor[a0:b0] = b"\x01" * (b0 - a0)
                for poly in me.polygons:
                    val = 1.0 if isdoor[poly.vertices[0]] else 0.0
                    for li in poly.loop_indices:
                        uvm.data[li].uv = (val, val)
                me.uv_layers.active_index = 0
            if proxy:
                c, r, blend = proxy
                nrm = []
                me.calc_loop_triangles()
                for v in me.vertices:
                    rel = Vector(((v.co.x - c.x) / (r.x * r.x), (v.co.y - c.y) / (r.y * r.y), (v.co.z - c.z) / (r.z * r.z)))
                    pn = rel.normalized() if rel.length > 1e-6 else Vector((0, 0, 1))
                    nrm.append(v.normal.lerp(pn, blend).normalized())
                for poly in me.polygons:
                    poly.use_smooth = True
                me.normals_split_custom_set_from_vertices(nrm)
            ob = bpy.data.objects.new(oname, me)
            bpy.context.scene.collection.objects.link(ob)
            if oname in self.origins:
                o = self.origins[oname]
                me.transform(Matrix.Translation(-o))
                ob.location = o
            objs.append(ob)
        return objs

    def export(self, subdir, fname=None):
        # ENV_BRIEF §2.3 binding prop sizes: resize at the source (before UVs are laid out, so texel density is kept)
        k = RESIZE.get(fname or self.name)
        if k:
            for plist in self.parts.values():
                for bm, _, _ in plist:
                    bmesh.ops.scale(bm, vec=(k, k, k), verts=bm.verts)
            self.origins = {o: v * k for o, v in self.origins.items()}
        self._doorvols = []
        for pbm, kind, _ in self.parts.pop("__doorvol__", []):
            pbm.verts.ensure_lookup_table()
            o, px, py, pz = [v.co.copy() for v in pbm.verts]
            A = Matrix.Identity(4)
            for r_ in range(3):
                A[r_][0], A[r_][1], A[r_][2], A[r_][3] = (px - o)[r_], (py - o)[r_], (pz - o)[r_], o[r_]
            self._doorvols.append((A, kind))
            pbm.free()
        if self._doorvols:
            cut = 0
            for A, kind in self._doorvols:
                Ai = A.inverted()
                for obj, plist in self.parts.items():
                    for bm, _, _ in plist:
                        if id(bm) in self._doorparts:
                            continue
                        bmesh.ops.transform(bm, matrix=Ai, verts=bm.verts)
                        cut += clip_box(bm)
                        bmesh.ops.transform(bm, matrix=A, verts=bm.verts)
            print("[envart] doors:", len(self._doorvols), "parts clipped:", cut)
        if subdir == "buildings" and os.environ.get("ENVART_NOMERGE") != "1":
            used = merge_parts(self.parts)
            print("[envart] merged materials:", len(used), sorted(used))
        objs = self.build()
        for i, (A, kind) in enumerate(self._doorvols):
            ex, ey, ez = [Vector((A[0][c], A[1][c], A[2][c])) for c in range(3)]
            cen = A @ Vector((0.5, 0.5, 0.5))
            xa = ex.normalized()
            za = (ez - xa * ez.dot(xa)).normalized()
            ya = za.cross(xa)
            emp = bpy.data.objects.new("DoorVolume_%d_%s" % (i, kind), None)
            R = Matrix((xa, ya, za)).transposed().to_4x4()
            emp.matrix_world = Matrix.Translation(cen) @ R @ Matrix.Diagonal((ex.length / 2, abs(ey.dot(ya)) / 2, ez.dot(za) / 2, 1.0))
            bpy.context.scene.collection.objects.link(emp)
            objs.append(emp)
        path = os.path.join(os.environ.get("ENVART_OUT", ENV), subdir, (fname or self.name) + ".glb")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True,
                                  export_normals=True, export_vertex_color="ACTIVE", export_yup=True,
                                  export_animations=False, export_materials="EXPORT")
        tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs if o.type == "MESH")
        print("[envart] wrote", os.path.relpath(path, ROOT), "tris", tris)
        for o in objs:
            me = o.data
            bpy.data.objects.remove(o)
            if me is not None:
                bpy.data.meshes.remove(me)
        self.parts.clear()
        self._doorparts = set()
        return path


def chunk_rock(r, loc=(0, 0, 0), scale=(1.2, 1.0, 0.85), seed=0, cuts=8, cut_depth=(0.72, 0.9), bev=0.08, sink=0.3, sub=3):
    """Palia-style chunky rock: lumpy sphere sliced by random planes (soft chiselled facets), bevelled
    and smoothed so the facets read as broad painted planes rather than hard polygons."""
    rnd = random.Random(seed)
    bm = ico(1.0, sub)
    off = Vector((seed * 2.1, seed * 4.7, seed * 1.3))
    for v in bm.verts:
        d = v.co.normalized()
        v.co = d * (1.0 + 0.12 * noise.noise(d * 1.3 + off))
    for k in range(cuts):
        el = rnd.uniform(-0.1, 0.95) if k else 1.0
        az = rnd.uniform(0, 2 * math.pi)
        n = Vector((math.cos(az) * (1 - el * el) ** 0.5, math.sin(az) * (1 - el * el) ** 0.5, el)).normalized()
        dist = rnd.uniform(*cut_depth)
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        res = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=n * dist, plane_no=n, clear_outer=True)
        edges = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if edges:
            try:
                bmesh.ops.edgeloop_fill(bm, edges=edges)
            except Exception:
                bmesh.ops.holes_fill(bm, edges=edges, sides=0)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.01)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bevel(bm, bev, 2, angle=20)
    s = scale if isinstance(scale, (tuple, list)) else (scale,) * 3
    xf(bm, scale=(r * s[0], r * s[1], r * s[2]))
    zmin = min(v.co.z for v in bm.verts)
    xf(bm, loc=(loc[0], loc[1], loc[2] - zmin - (r * s[2] * 2) * sink * 0.5))
    return bm
