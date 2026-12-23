"""Hearthvale art library: procedural KayKit-style low-poly modelling helpers for bpy (Blender 4.2).

Every model uses ONE shared gradient palette texture (assets/custom/palette.png). Each part is
coloured by a palette swatch name; the part gets a soft vertical gradient (lighter top, darker base)
by mapping its height into the swatch's gradient — the same trick KayKit uses.

Conventions (Blender space; the glTF exporter turns +Z into +Y):
  * +Z up, model FRONT faces Blender +Y (== Godot -Z).
  * origin at base centre (tools: at the grip, shaft along +Z).
  * units = KayKit character units (a KayKit adventurer is ~2.3 tall).
"""
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix, Euler

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CUSTOM = os.path.join(ROOT, "assets", "custom")
PALETTE_PNG = os.path.join(CUSTOM, "palette.png")

# ---------------------------------------------------------------- palette
# name: (top colour, bottom colour) as hex. Gradients are subtle, like KayKit.
PAL = {
    # woods
    "wood": ("#b4804f", "#8d5d36"), "wood_light": ("#d9a96c", "#b98a52"), "wood_dark": ("#7a4c2c", "#5a361f"),
    "wood_red": ("#a0563a", "#7c3d28"), "bark": ("#8a5f3e", "#5e3e27"), "wood_grey": ("#a39a8d", "#7f776b"),
    "log_end": ("#f0cf93", "#e0b676"), "ring": ("#c9995c", "#c9995c"),
    # metals
    "iron": ("#c9d1d8", "#8b96a1"), "iron_dark": ("#7c8792", "#56606b"), "steel_hi": ("#f2f6fa", "#d3dbe3"),
    "copper": ("#e8955a", "#b9643a"), "copper_dark": ("#a9532f", "#7d3a22"), "gold": ("#ffd75a", "#e2a52a"),
    "gold_dark": ("#c88a1e", "#9c6a14"), "brass": ("#e6c25c", "#b8913a"),
    # stone & ground
    "stone": ("#a9a6a1", "#7e7a75"), "stone_dark": ("#7a7671", "#5c5853"), "stone_light": ("#c8c5bf", "#a7a39d"),
    "soil": ("#7a5233", "#5b3a22"), "soil_dark": ("#5d3c24", "#432a18"), "soil_wet": ("#4f3320", "#3a2415"),
    "sand": ("#e2cf9c", "#c9b27c"),
    # greens
    "leaf": ("#8fcf4f", "#4f9a35"), "leaf_dark": ("#5ea83d", "#3a7a2c"), "leaf_light": ("#b6e36a", "#7fc04a"),
    "leaf_yellow": ("#d6e36a", "#a7bd45"), "grass": ("#9ad35a", "#5aa03a"), "stem": ("#7cb84a", "#5a9238"),
    "moss": ("#a5c95a", "#789c3e"), "herb": ("#7fd6a0", "#3f9f6a"), "pine": ("#4f9a5a", "#2f6a3e"),
    # produce
    "carrot": ("#ff9a3c", "#e06a1e"), "tomato": ("#ff5a4a", "#d0302a"), "potato": ("#d9b27a", "#b38a55"),
    "wheat": ("#f6d77a", "#d8ad4a"), "wheat_stalk": ("#e2c56a", "#b9993f"), "pumpkin": ("#ffa13a", "#e0761e"),
    "strawberry": ("#ff4a5e", "#d12a40"), "seedling": ("#fff3a8", "#f0d870"), "corn": ("#ffe066", "#f0b933"),
    "corn_husk": ("#b9d870", "#8fb24f"), "onion": ("#f2d0a0", "#d9a670"), "onion_purple": ("#c46aa0", "#8f3f76"),
    "onion_skin": ("#e8b778", "#c98f4f"), "berry_blue": ("#6a7cff", "#3a48c8"), "berry_red": ("#ff4f7a", "#c82a52"),
    "flower_white": ("#ffffff", "#e8e4dc"), "flower_pink": ("#ff9ad0", "#e66aa8"), "flower_yellow": ("#ffe15a", "#f0b42a"),
    "flower_blue": ("#8ab8ff", "#5a84e8"), "flower_purple": ("#c79aff", "#9a6ae0"), "flower_red": ("#ff6a6a", "#e03c48"),
    "mush_red": ("#ff6050", "#d6382e"), "mush_brown": ("#c98a55", "#9c6236"), "mush_stem": ("#fff2dc", "#e6d2b4"),
    "mush_purple": ("#b07ae8", "#7f4cc0"), "spot": ("#fffaf0", "#f4ead8"),
    # cloth / misc
    "burlap": ("#d9bb84", "#b8955e"), "burlap_dark": ("#a98758", "#8a6b40"), "rope": ("#d8b878", "#b08f52"),
    "cloth_red": ("#e0584a", "#b23a32"), "cloth_blue": ("#5a8ad8", "#3a62a8"), "cloth_green": ("#6ab85a", "#4a8a3e"),
    "cloth_yellow": ("#f0c84a", "#c9a032"), "cloth_cream": ("#f6ecd2", "#ddcfae"), "cloth_purple": ("#9a6ac8", "#6f4a9a"),
    "straw": ("#f2d67a", "#d2ae4f"), "paper": ("#fbf3df", "#e8dcbd"), "ink": ("#4a3a2e", "#3a2c22"),
    "white": ("#ffffff", "#ececec"), "black": ("#2a2630", "#1c1a20"), "eye": ("#1e1c24", "#1e1c24"),
    "eye_hi": ("#ffffff", "#ffffff"), "blush": ("#ff9a9a", "#ff8a8a"), "glow_warm": ("#fff1b0", "#ffd36a"),
    "glow_green": ("#e9ff9a", "#b8f05a"), "glass": ("#cfeeff", "#a6d6f2"), "water": ("#7fd0f0", "#4aa6d6"),
    "red_paint": ("#e04a3a", "#b8322a"), "blue_paint": ("#4a8ae0", "#2f62b0"), "green_paint": ("#5ab05a", "#3a8a3e"),
    # gems/crystals with a clear root-to-tip gradient (light core/tip, saturated root)
    "bug_leg": ("#5e4636", "#3f2e24"), "wing_dot": ("#f2f6ff", "#d9e3f4"), "fin_moon": ("#e4d8ff", "#a993e8"),
    "boot_leather": ("#8a6244", "#5e3f2a"), "boot_sole": ("#4a3a30", "#352920"), "drift": ("#c9c2b4", "#9a9286"),
    "line_mint": ("#d6f0e8", "#a8d4c6"), "lilac_cloth": ("#c9b2e6", "#9a7ec4"), "tag_cream": ("#f6ecd6", "#e2d4b4"),
    "bottle_green": ("#8fc9a0", "#4f9a6e"),
    "sea_glass": ("#bfe6d2", "#7fbfa4"), "cork": ("#d9b27a", "#a8794a"), "thread_red": ("#e0474c", "#b02e36"),
    "pond_weed": ("#7fa84a", "#4f7a30"), "chest_oak": ("#a8774a", "#7a5230"), "fish_iris": ("#f2c86a", "#d89a3a"), "pearl": ("#f4f0e6", "#c9c4d6"), "fin_koi": ("#ffb08a", "#f07a4a"),
    "strawberry_seed": ("#f6c9a0", "#e89a7a"),
    "crystal_g": ("#d9f6ff", "#4f9fdc"), "crystal_pink_g": ("#ffd0ec", "#cf5aa8"), "crystal_purple_g": ("#dcc4ff", "#7446c8"),
    "starsteel_g": ("#cfc8ff", "#4f48c4"), "garnet_g": ("#ff8fa3", "#9c1f3a"), "topaz_g": ("#ffe08a", "#d67f22"),
    "sapphire_g": ("#8fb4ff", "#2440bd"), "heart_g": ("#ffd3ec", "#ea78bc"),
    "crystal": ("#c8f4ff", "#7ac8f2"), "crystal_pink": ("#ffc8f0", "#e08ad6"), "crystal_purple": ("#d0a8ff", "#9a6ae6"),
    "pie_crust": ("#f2c27a", "#d49a4f"), "pie_fill": ("#a83a6a", "#7a2450"), "bowl": ("#f4ede0", "#d8cdb8"),
    "soup_orange": ("#ffa64a", "#e88430"), "soup_brown": ("#c08a55", "#a06a3a"), "char": ("#6a4228", "#4a2c1a"),
    "grill": ("#f0b070", "#c8844a"), "butter": ("#fff08a", "#f8d85a"), "plate": ("#ffffff", "#e4ebf0"),
    # fish
    "fish_silver": ("#d8e4ee", "#8fa6ba"), "fish_belly": ("#fbfbf4", "#e8e8dc"), "minnow": ("#bfd6c8", "#7fa08c"),
    "trout": ("#9ab87a", "#6a8a56"), "trout_pink": ("#ff9a9a", "#ef7a86"), "bass": ("#6a9a4a", "#4a7234"),
    "bass_dark": ("#3a5a2a", "#2a421e"), "carp": ("#d8a050", "#a8742e"), "carp_dark": ("#8a5a26", "#6a421a"),
    "salmon": ("#9aaab8", "#6a7a8a"), "salmon_red": ("#ff7a5a", "#e05a40"), "koi_white": ("#ffffff", "#f0ece6"),
    "koi_orange": ("#ff7a2a", "#f05a1a"), "koi_black": ("#2a2a30", "#1e1e24"), "fin": ("#f2c27a", "#d8a05a"),
    "fin_red": ("#ff8a6a", "#e86a4a"), "fin_grey": ("#b8c4cc", "#8a98a4"),
    # bugs
    "wing_blue": ("#7ad0ff", "#4a9af0"), "wing_orange": ("#ffb84a", "#f08a2a"), "wing_clear": ("#e4f6ff", "#bfe6fa"),
    "wing_moth": ("#e8dcc4", "#c8b898"), "beetle_green": ("#4ad08a", "#2a9a62"), "beetle_shell": ("#3a6ad8", "#2a4aa8"),
    "ladybug": ("#ff3a3a", "#d82020"), "dragonfly": ("#3ad0c8", "#2a9aa0"), "firefly_body": ("#5a4a3a", "#3a2e24"),
    "moth_body": ("#c8b89a", "#a8987a"), "bug_black": ("#2e2a34", "#1e1a22"),
    "rust": ("#c86a3a", "#9a4a26"), "plum": ("#8a4a8a", "#5f2e5f"),
    # v2 additions (tiers, new species, soil beds, bait)
    "starsteel": ("#a89cff", "#5f5ad8"), "starglow": ("#e6dcff", "#b9a6ff"), "star_blue": ("#8fd8ff", "#5aa0f0"),
    "gold_hi": ("#fff3b0", "#ffe07a"), "perch": ("#d8d060", "#a8a83a"), "perch_bar": ("#5a6a2a", "#44521e"),
    "catfish": ("#8a8a7a", "#5e5e52"), "sturgeon": ("#8a96a2", "#5e6a76"), "moonfish": ("#d8e6ff", "#a0b4e8"),
    "sunscale": ("#ffd04a", "#ff9a2a"), "jewel_teal": ("#3ae0c8", "#2a8ab8"), "jewel_violet": ("#c070ff", "#7a3ad8"),
    "oak_bark": ("#9a7048", "#6e4c2e"), "maple_bark": ("#a45a3a", "#7a3e26"), "maple_leaf": ("#ff7a3a", "#e0482a"),
    "elder_bark": ("#5e5048", "#3e342e"), "starwood_bark": ("#e8e0f4", "#b8acd8"), "amber": ("#ffb84a", "#e0841a"),
    "blueprint": ("#6aa8e8", "#3e78c0"), "ribbon": ("#ff6a7a", "#d8405a"), "plank_paint": ("#e8dcc0", "#c8b896"),
    "rose": ("#f0a0b0", "#d07890"), "sage": ("#a8c890", "#7ea068"), "teal_paint": ("#5ab8b0", "#3a8a88"),
    "worm": ("#f0a0a0", "#d07a80"), "cricket": ("#7a8a3a", "#5a6a2a"), "grub_glow": ("#d8ff8a", "#9ae05a"),
}
_PAL_KEYS = list(PAL.keys())
CELL = 32
COLS = 16


def _hex(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return c  # byte images take sRGB values directly


def palette_size():
    rows = (len(_PAL_KEYS) + COLS - 1) // COLS
    return COLS * CELL, rows * CELL


def build_palette_png():
    """Writes assets/custom/palette.png (32px gradient swatches)."""
    w, h = palette_size()
    img = bpy.data.images.new("hv_palette_gen", w, h, alpha=False)
    px = [0.0] * (w * h * 4)
    for i, k in enumerate(_PAL_KEYS):
        top, bot = _hex(PAL[k][0]), _hex(PAL[k][1])
        cx, cy = i % COLS, i // COLS
        for yy in range(CELL):
            t = min(1.0, max(0.0, (yy - 3) / (CELL - 7)))  # 0 at bottom of cell, 1 at top
            col = [bot[j] + (top[j] - bot[j]) * t for j in range(3)]
            py = h - 1 - (cy * CELL + (CELL - 1 - yy))  # row 0 at image top
            for xx in range(CELL):
                o = (py * w + cx * CELL + xx) * 4
                px[o:o + 4] = [col[0], col[1], col[2], 1.0]
    img.pixels = px
    img.filepath_raw = PALETTE_PNG
    img.file_format = "PNG"
    os.makedirs(CUSTOM, exist_ok=True)
    img.save()
    bpy.data.images.remove(img)


def swatch_uv(name, t):
    """UV inside swatch `name`, t in 0..1 (bottom..top of the gradient)."""
    i = _PAL_KEYS.index(name)
    w, h = palette_size()
    cx, cy = i % COLS, i // COLS
    u = (cx * CELL + CELL * 0.5) / w
    # image row 0 is at the top; v=1 at top in UV space
    top_px = cy * CELL + 4
    bot_px = cy * CELL + CELL - 4
    py = bot_px + (top_px - bot_px) * t
    v = 1.0 - py / h
    return u, v


# ---------------------------------------------------------------- materials
_MATS = {}


def get_palette_image():
    img = bpy.data.images.get("palette.png")
    if img is None:
        if not os.path.exists(PALETTE_PNG):
            build_palette_png()
        img = bpy.data.images.load(PALETTE_PNG)
        img.name = "palette.png"
    return img


def material(kind):
    """kind: 'matte' | 'metal' | 'glow' | 'gloss' | 'shine' (gloss + soft emission)."""
    name = "hv_" + kind
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = get_palette_image()
    tex.interpolation = "Linear"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = {"matte": 0.9, "metal": 0.38, "glow": 0.6, "gloss": 0.35, "shine": 0.25}[kind]
    bsdf.inputs["Metallic"].default_value = {"metal": 0.55}.get(kind, 0.0)
    bsdf.inputs["Specular IOR Level"].default_value = {"gloss": 0.5, "metal": 0.5}.get(kind, 0.2)
    m.use_backface_culling = True
    if kind in ("glow", "shine"):
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 2.5 if kind == "glow" else 0.45
    return m


MAT_ORDER = ["matte", "metal", "glow", "gloss"]


# ---------------------------------------------------------------- geometry primitives (return bmesh)
def _bm():
    return bmesh.new()


def xf(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    """Scale, then rotate (XYZ degrees), then translate."""
    if not isinstance(scale, (tuple, list)):
        scale = (scale, scale, scale)
    m = Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4() \
        @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def bevel_all(bm, w, seg=2, angle=None):
    edges = bm.edges[:]
    if angle is not None:
        edges = [e for e in edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(angle)]
    if w > 0 and edges:
        bmesh.ops.bevel(bm, geom=edges, offset=w, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
    return bm


def box(sx, sy, sz, bevel=0.0, seg=2, loc=(0, 0, 0), rot=(0, 0, 0), base=False):
    """Box of full size sx,sy,sz centred at loc (or standing on loc if base=True)."""
    bm = _bm()
    bmesh.ops.create_cube(bm, size=1.0)
    xf(bm, scale=(sx, sy, sz))
    if bevel:
        bevel_all(bm, min(bevel, min(sx, sy, sz) * 0.45), seg)
    if base:
        xf(bm, loc=(0, 0, sz / 2))
    return xf(bm, loc=loc, rot=rot)


def cyl(r1, r2=None, h=1.0, segs=10, bevel=0.0, seg=2, loc=(0, 0, 0), rot=(0, 0, 0), caps=True):
    """Cylinder/cone standing on z=0 up to z=h, then transformed."""
    if r2 is None:
        r2 = r1
    bm = _bm()
    bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=h)
    xf(bm, loc=(0, 0, h / 2))
    if bevel and caps:
        cap_edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(50)]
        bmesh.ops.bevel(bm, geom=cap_edges, offset=bevel, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
    return xf(bm, loc=loc, rot=rot)


def lathe(profile, segs=12, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), phase=0.0):
    """Revolve [(radius, z), ...] (bottom to top) around Z. r==0 ends become poles."""
    bm = _bm()
    rings = []
    for (r, z) in profile:
        if r <= 1e-6:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            ring = []
            for i in range(segs):
                a = 2 * math.pi * i / segs + phase
                ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
            rings.append(ring)
    for a, b in zip(rings[:-1], rings[1:]):
        if len(a) == 1 and len(b) == 1:
            continue
        if len(a) == 1:
            for i in range(segs):
                bm.faces.new((a[0], b[i], b[(i + 1) % segs]))
        elif len(b) == 1:
            for i in range(segs):
                bm.faces.new((a[(i + 1) % segs], a[i], b[0]))
        else:
            for i in range(segs):
                bm.faces.new((a[i], a[(i + 1) % segs], b[(i + 1) % segs], b[i]))
    if len(rings[0]) > 1:
        bm.faces.new(list(reversed(rings[0])))
    if len(rings[-1]) > 1:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return xf(bm, loc=loc, rot=rot, scale=scale)


def sphere(r=1.0, segs=10, rings=6, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    prof = []
    for i in range(rings + 1):
        a = -math.pi / 2 + math.pi * i / rings
        prof.append((r * math.cos(a) if 0 < i < rings else 0.0, r * math.sin(a)))
    return lathe(prof, segs, loc=loc, rot=rot, scale=scale)


def ico(r=1.0, subdiv=1, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    bm = _bm()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv + 1, radius=r)  # subdiv 0 = 20 faces
    return xf(bm, loc=loc, rot=rot, scale=scale)


def rock(r=1.0, subdiv=1, jitter=0.18, seed=1, flat_bottom=True, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), soft=True):
    """Chunky rounded rock: jittered icosphere, smooth-subdivided, optionally flattened base (sits on z=0)."""
    rnd = random.Random(seed)
    bm = ico(r, subdiv)
    for v in bm.verts:
        v.co *= 1.0 + rnd.uniform(-jitter, jitter)
    if flat_bottom:
        for v in bm.verts:
            if v.co.z < -0.35 * r:
                v.co.z = -0.35 * r
        xf(bm, loc=(0, 0, 0.35 * r))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001 * r)
    if soft:   # rounded, hand-carved boulder instead of hard triangle facets (AD: nothing faceted)
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True, smooth=0.9)
    return xf(bm, loc=loc, rot=rot, scale=scale)


def leaf(length=1.0, width=0.35, thick=0.025, segs=5, bend=25.0, fold=0.25, tip=1.0, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    """Leaf along +Y from origin, lying in XY, curving up (+Z) by `bend` degrees, folded along the midrib."""
    bm = _bm()
    rows = []
    for i in range(segs + 1):
        t = i / segs
        w = width * (math.sin(math.pi * min(1.0, t * (0.95 if tip else 1.0))) ** 0.75) * 0.5
        if i == segs and tip:
            w = 0.0
        y = length * t
        # bend: arc upward then droop
        ang = math.radians(bend) * (1 - 2 * t) * 1.0
        z = length * math.sin(math.radians(bend)) * t * (1 - t) * 1.6
        row = [bm.verts.new((-w, y, z + w * fold)), bm.verts.new((0, y, z)), bm.verts.new((w, y, z + w * fold))]
        rows.append(row)
    for a, b in zip(rows[:-1], rows[1:]):
        for j in range(2):
            vs = [a[j], a[j + 1], b[j + 1], b[j]]
            if len(set(v.co.to_tuple(5) for v in vs)) < 3:
                continue
            uniq = []
            for v in vs:
                if all((v.co - u.co).length > 1e-6 for u in uniq):
                    uniq.append(v)
            if len(uniq) >= 3:
                try:
                    bm.faces.new(uniq)
                except ValueError:
                    pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thick)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return xf(bm, loc=loc, rot=rot, scale=scale)


def flat_shape(points2d, thick=0.02, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    """Extruded 2D polygon (in XY), thickness along Z centred on 0."""
    bm = _bm()
    vs = [bm.verts.new((x, y, -thick / 2)) for (x, y) in points2d]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    top = [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]
    for v in top:
        v.co.z += thick
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return xf(bm, loc=loc, rot=rot, scale=scale)


def tube(points, radius=0.05, segs=6, radii=None, closed_ends=True):
    """Tube along a polyline of 3D points (for stems, handles, rope)."""
    bm = _bm()
    pts = [Vector(p) for p in points]
    rings = []
    prev_n = None
    for i, p in enumerate(pts):
        if i == 0:
            d = (pts[1] - p).normalized()
        elif i == len(pts) - 1:
            d = (p - pts[i - 1]).normalized()
        else:
            d = ((pts[i + 1] - p).normalized() + (p - pts[i - 1]).normalized()).normalized()
        if prev_n is None:
            up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
            n = d.cross(up).normalized()
        else:
            n = (prev_n - d * prev_n.dot(d)).normalized()
        prev_n = n
        b = d.cross(n).normalized()
        r = radii[i] if radii else radius
        ring = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            ring.append(bm.verts.new(p + (n * math.cos(a) + b * math.sin(a)) * r))
        rings.append(ring)
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    if closed_ends:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def subdivide_smooth(bm, cuts=1):
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True, smooth=1.0)
    return bm


def taper(bm, axis=2, f=lambda t: 1.0, lo=None, hi=None):
    """Scale cross-section perpendicular to axis by f(t), t = normalised position along axis."""
    vals = [v.co[axis] for v in bm.verts]
    lo = min(vals) if lo is None else lo
    hi = max(vals) if hi is None else hi
    for v in bm.verts:
        t = (v.co[axis] - lo) / max(1e-6, hi - lo)
        s = f(t)
        for k in range(3):
            if k != axis:
                v.co[k] *= s
    return bm


def bend(bm, axis_along=2, axis_dir=1, amount=0.2, power=2.0):
    """Offset along axis_dir by amount * t^power, t normalised along axis_along."""
    vals = [v.co[axis_along] for v in bm.verts]
    lo, hi = min(vals), max(vals)
    for v in bm.verts:
        t = (v.co[axis_along] - lo) / max(1e-6, hi - lo)
        v.co[axis_dir] += amount * (t ** power)
    return bm


def stem(m, pts, r0, r1, col="stem", segs=6):
    radii = [r0 + (r1 - r0) * i / (len(pts) - 1) for i in range(len(pts))]
    m.add(tube(pts, radii=radii, segs=segs), col)


def split_band(bm, nrm, cen, off, width, zmin=0.05):
    """Move the faces whose centre lies within `width` of a plane into a new bmesh (a vein)."""
    sel = [f for f in bm.faces if abs((f.calc_center_median() - cen).dot(nrm) - off) < width and f.calc_center_median().z > zmin]
    if not sel:
        return None
    out = bmesh.new()
    vm = {}
    for f in sel:
        vs = []
        for v in f.verts:
            if v not in vm:
                vm[v] = out.verts.new(v.co)
            vs.append(vm[v])
        out.faces.new(vs)
    bmesh.ops.delete(bm, geom=sel, context="FACES_ONLY")
    return out


# ---------------------------------------------------------------- model assembly
class Model:
    def __init__(self, name):
        self.name = name
        self.parts = []  # (bm, col, mat, group, grad, smooth)
        self.pivots = {}

    def add(self, bm, col, mat="matte", group=None, grad=True, smooth=True, sharp=40.0, grad_range=None, surf=None, paint=None):
        """grad: True = per-part vertical gradient, False = flat (middle), float = fixed t.
        surf: texture surface (see SURF); default inferred from the colour name."""
        assert col in PAL, col
        if surf:
            assert surf in SURF, surf
        self.parts.append(dict(bm=bm, col=col, mat=mat, group=group, grad=grad, smooth=smooth, sharp=sharp, gr=grad_range, surf=surf, paint=paint))
        return bm

    def xform(self, rot=(0, 0, 0), loc=(0, 0, 0), scale=(1, 1, 1)):
        """Transform every part (e.g. lay an item down, or rescale a whole model)."""
        for p in self.parts:
            xf(p["bm"], rot=rot, loc=loc, scale=scale)
            if p["gr"]:
                sc = scale if not isinstance(scale, (tuple, list)) else scale[2]
                p["gr"] = (p["gr"][0] * sc + loc[2], p["gr"][1] * sc + loc[2])
        for k in self.pivots:
            self.pivots[k] = Euler([math.radians(a) for a in rot]).to_matrix() @ (self.pivots[k] * (scale if not isinstance(scale, (tuple, list)) else 1)) + Vector(loc)
        return self

    def pivot(self, group, loc):
        """Origin for a separate child mesh (e.g. WingL hinge)."""
        self.pivots[group] = Vector(loc)

    def build(self):
        """Create Blender objects (v4: UV-unwrapped, textured by surface type, vertex-colour tinted).
        Returns list of objects (main first)."""
        groups = {}
        for p in self.parts:
            groups.setdefault(p["group"], []).append(p)
        objs = []
        for g, parts in sorted(groups.items(), key=lambda kv: (kv[0] is not None, kv[0] or "")):
            name = g or self.name
            out = bmesh.new()
            uv = out.loops.layers.uv.new("UVMap")
            vc = out.loops.layers.float_color.new("Col")
            mats_used = []
            for p in parts:
                bm = p["bm"]
                bm.normal_update()
                for e in bm.edges:
                    e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) <= math.radians(p["sharp"])
                surf = p.get("surf") or surface_of(p["col"])
                if SURF[surf][1] == "unit" and surf != "shell":
                    _, _, ev = _pca(bm)
                    if ev[2] > ev[0] * 0.02:  # not a thin sheet: leafy blob / chunky fin
                        surf = {"leaf": "foliage", "fin": "smooth", "wing": "smooth"}[surf]
                key = material_key(surf, p["mat"], p["col"])
                if key not in mats_used:
                    mats_used.append(key)
                mi = mats_used.index(key)
                uvs = part_uvs(bm, surf)
                cols = part_colours(bm, p)
                vmap = {v: out.verts.new(v.co) for v in bm.verts}
                for f in bm.faces:
                    try:
                        nf = out.faces.new([vmap[v] for v in f.verts])
                    except ValueError:
                        continue
                    nf.smooth = p["smooth"]
                    nf.material_index = mi
                    for l_src, l_dst in zip(f.loops, nf.loops):
                        l_dst[uv].uv = uvs[l_src.index] if l_src.index in uvs else (0.0, 0.0)
                        l_dst[vc] = cols[l_src.vert.index]
                for e in bm.edges:
                    ne = out.edges.get([vmap[e.verts[0]], vmap[e.verts[1]]])
                    if ne:
                        ne.smooth = e.smooth
                bm.free()
            me = bpy.data.meshes.new(name)
            out.to_mesh(me)
            out.free()
            for k in mats_used:
                me.materials.append(surface_material(*k))
            ob = bpy.data.objects.new(name, me)
            bpy.context.scene.collection.objects.link(ob)
            if g in self.pivots:
                pv = self.pivots[g]
                me.transform(Matrix.Translation(-pv))
                ob.location = pv
            objs.append(ob)
        return objs


# ---------------------------------------------------------------- v4 surfaces: textures, UVs, vertex colours
TEX_DIR = os.path.join(CUSTOM, "textures")
# surface -> (tile size in metres, mapping)   mapping: tile | unit (one texture across the part, for leaves/wings)
SURF = {
    "wood": (0.6, "tile"), "endgrain": (0.0, "cap"), "bark": (1.0, "tile"), "metal": (0.4, "tile"), "metal_soft": (0.4, "tile"),
    "leather": (0.3, "tile"), "rope": (0.12, "tile"), "cloth": (0.5, "tile"), "burlap": (0.45, "tile"),
    "leaf": (0.0, "unit"), "foliage": (0.6, "tile"), "skin": (0.5, "tile"), "scales": (0.42, "tile"),
    "fin": (0.0, "unit"), "stone": (0.9, "tile"), "soil": (1.6, "tile"), "paper": (0.5, "tile"), "straw": (0.4, "tile"),
    "smooth": (1.0, "tile"), "ceramic": (0.6, "tile"), "crust": (0.35, "tile"), "shell": (0.0, "unit"), "wing": (0.0, "unit"),
}


def surface_of(col):
    """Default surface for a palette colour (parts can override with add(..., surf=))."""
    c = col
    if c in ("log_end", "ring"):
        return "endgrain"
    if c.endswith("bark") or c == "bark":
        return "bark"
    if c.startswith("wood") or c in ("plank_paint",):
        return "wood"
    if c in ("iron", "iron_dark", "steel_hi", "copper", "copper_dark", "gold", "gold_dark", "gold_hi", "brass", "starsteel", "rust", "sturgeon"):
        return "metal"
    if c.startswith("cloth") or c in ("ribbon", "blueprint"):
        return "cloth"
    if c.startswith("burlap"):
        return "burlap"
    if c == "rope":
        return "rope"
    if c in ("leaf", "leaf_dark", "leaf_light", "leaf_yellow", "grass", "herb", "moss", "corn_husk", "pine", "maple_leaf", "sage"):
        return "leaf"
    if c in ("stone", "stone_dark", "stone_light"):
        return "stone"
    if c.startswith("soil") or c == "sand":
        return "soil"
    if c in ("paper", "ink"):
        return "paper"
    if c in ("straw", "wheat_stalk", "wheat"):
        return "straw"
    if c in ("pie_crust", "grill", "char"):
        return "crust"
    if c in ("bowl", "plate"):
        return "ceramic"
    if c.startswith("fin"):
        return "fin"
    if c in ("fish_silver", "fish_belly", "minnow", "trout", "trout_pink", "bass", "bass_dark", "carp", "carp_dark", "salmon",
             "salmon_red", "koi_white", "koi_orange", "koi_black", "perch", "perch_bar", "catfish", "moonfish", "sunscale"):
        return "scales"
    if c.startswith("wing"):
        return "wing"
    if c in ("beetle_green", "beetle_shell", "ladybug", "jewel_teal", "jewel_violet", "dragonfly"):
        return "shell"
    if c.endswith("_g") or c in ("glass", "crystal", "crystal_pink", "crystal_purple", "eye", "eye_hi", "white", "black", "glow_warm", "glow_green",
             "starglow", "star_blue", "water", "grub_glow", "red_paint", "blue_paint", "green_paint", "teal_paint"):
        return "smooth"
    return "skin"


def _lin(hexs):
    h = hexs.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return [((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c]


def part_colours(bm, p):
    """Per-vertex linear colour: palette gradient x curvature (edge highlight / crevice shade) x small jitter."""
    top, bot = _lin(PAL[p["col"]][0]), _lin(PAL[p["col"]][1])
    zs = [v.co.z for v in bm.verts]
    lo, hi = (p["gr"] if p["gr"] else (min(zs), max(zs)))
    rnd = random.Random(hash((p["col"], len(bm.verts), round(sum(zs), 3))) & 0xffff)
    jit = 1.0 + rnd.uniform(-0.04, 0.04)
    bm.verts.ensure_lookup_table()
    out = {}
    for v in bm.verts:
        if p["grad"] is True:
            t = (v.co.z - lo) / max(1e-6, hi - lo)
        elif p["grad"] is False:
            t = 0.5
        else:
            t = float(p["grad"])
        t = max(0.0, min(1.0, t))
        c = [bot[k] + (top[k] - bot[k]) * t for k in range(3)]
        pt = p.get("paint")          # painted pattern: callable(co) -> linear rgb, or {vertex index: linear rgb}
        if pt is not None:
            c = list(pt[v.index]) if isinstance(pt, dict) else list(pt(v.co))
        conv = 0.0
        if v.link_edges:
            n = v.normal
            for e in v.link_edges:
                o = e.other_vert(v)
                d = o.co - v.co
                if d.length > 1e-6:
                    conv += d.normalized().dot(n)
            conv /= len(v.link_edges)
        # conv < 0: convex (edge) -> highlight ; conv > 0: concave -> shade
        f = 1.0 + max(-0.25, min(0.3, -conv * 0.6)) * (0.6 if conv < 0 else 0.9)
        if pt is not None:
            f = 1.0 + (f - 1.0) * 0.35     # painted parts carry their own shading; keep only a hint of the edge light
        f *= jit
        out[v.index] = (c[0] * f, c[1] * f, c[2] * f, 1.0)
    return out


def _pca(bm):
    pts = [v.co for v in bm.verts]
    n = len(pts)
    cen = sum(pts, Vector()) / n
    cov = [[0.0] * 3 for _ in range(3)]
    for p in pts:
        d = p - cen
        for a in range(3):
            for b in range(3):
                cov[a][b] += d[a] * d[b] / n
    try:
        import numpy as np
        w, V = np.linalg.eigh(np.array(cov))
        order = list(reversed(range(3)))
        axes = [Vector(V[:, i]).normalized() for i in order]
        ev = [float(w[i]) for i in order]
    except Exception:
        axes = [Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((0, 1, 0))]
        ev = [1, 1, 1]
    # make it right-handed & stable
    if axes[0].dot(Vector((0.1, 0.2, 1.0))) < 0:
        axes[0] = -axes[0]
    axes[2] = axes[0].cross(axes[1]).normalized()
    return cen, axes, ev


def part_uvs(bm, surf):
    """loop index -> (u, v). Grain/length runs along u (the part's principal axis)."""
    bm.verts.index_update()
    li = 0
    for f in bm.faces:
        for l in f.loops:
            l.index = li
            li += 1
    tile, mode = SURF[surf]
    cen, (a, b, c), ev = _pca(bm)
    uvs = {}
    if mode == "unit" or (mode != "cap" and ev[2] < ev[0] * 0.004 and surf in ("leaf", "fin", "wing", "cloth", "paper")):
        pa = [v.co.dot(a) for v in bm.verts]
        pb = [v.co.dot(b) for v in bm.verts]
        a0, a1, b0, b1 = min(pa), max(pa), min(pb), max(pb)
        if mode != "unit":  # thin sheet of a tiled surface: planar tile mapping
            for f in bm.faces:
                for l in f.loops:
                    uvs[l.index] = (l.vert.co.dot(a) / tile, l.vert.co.dot(b) / tile)
            return uvs
        for f in bm.faces:
            for l in f.loops:
                uvs[l.index] = ((l.vert.co.dot(a) - a0) / max(1e-6, a1 - a0), (l.vert.co.dot(b) - b0) / max(1e-6, b1 - b0))
        return uvs
    if mode == "cap":  # end grain: centred rings on the cut face
        cen2 = sum((v.co for v in bm.verts), Vector()) / max(1, len(bm.verts))
        rad = max(((v.co - cen2) - a * (v.co - cen2).dot(a)).length for v in bm.verts) or 1.0
        for f in bm.faces:
            n = f.normal
            # cap faces: rings; side faces: plain wood-ish stretch
            ax = a if abs(n.dot(a)) > 0.6 else (b if abs(n.dot(b)) > abs(n.dot(c)) else c)
            p1 = ax.cross(Vector((0.3, 0.5, 0.8))).normalized()
            p2 = ax.cross(p1).normalized()
            for l in f.loops:
                d = l.vert.co - cen2
                uvs[l.index] = (0.5 + d.dot(p1) / (2.2 * rad), 0.5 + d.dot(p2) / (2.2 * rad))
        return uvs
    round_xs = ev[2] > ev[1] * 0.45
    rmean = sum(math.sqrt(max(0.0, (v.co - cen).dot(b) ** 2 + (v.co - cen).dot(c) ** 2)) for v in bm.verts) / max(1, len(bm.verts))
    for f in bm.faces:
        n = f.normal
        fc = f.calc_center_median() - cen
        if abs(n.dot(a)) > 0.75:                      # end caps: planar across the axis
            for l in f.loops:
                d = l.vert.co - cen
                uvs[l.index] = (d.dot(b) / tile + 0.37, d.dot(c) / tile + 0.61)
            continue
        if round_xs:                                   # cylindrical about the principal axis
            th0 = math.atan2(fc.dot(c), fc.dot(b))
            for l in f.loops:
                d = l.vert.co - cen
                th = math.atan2(d.dot(c), d.dot(b))
                dth = (th - th0 + math.pi) % (2 * math.pi) - math.pi
                uvs[l.index] = (d.dot(a) / tile, (th0 + dth) * max(rmean, 0.02) / tile)
        else:                                          # boxy: planar per side, u along the axis
            side = c if abs(n.dot(b)) > abs(n.dot(c)) else b
            for l in f.loops:
                d = l.vert.co - cen
                uvs[l.index] = (d.dot(a) / tile, d.dot(side) / tile)
    return uvs


FINISH = {  # finish -> (metallic, roughness multiplier, emission strength)
    "matte": (0.0, 1.0, 0.0), "metal": (0.75, 0.8, 0.0), "gloss": (0.0, 0.55, 0.0),
    "shine": (0.0, 0.45, 0.3), "glow": (0.0, 0.8, 3.0), "glass": (0.0, 0.35, 0.0),
}


def material_key(surf, finish, col):
    if finish in ("shine", "glow"):
        return (surf, finish, col)
    return (surf, finish, None)


_IMG = {}


def _tex(name, noncolor):
    path = os.path.join(TEX_DIR, name + ".png")
    img = _IMG.get(path)
    if img is None or img.name not in bpy.data.images:
        img = bpy.data.images.load(path, check_existing=True)
        img.colorspace_settings.name = "Non-Color" if noncolor else "sRGB"
        _IMG[path] = img
    return img


def surface_material(surf, finish, col):
    name = f"hv_{surf}_{finish}" + (f"_{col}" if col else "")
    m = bpy.data.materials.get(name)
    if m:
        return m
    metal, rmul, emis = FINISH[finish]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    alb = nt.nodes.new("ShaderNodeTexImage"); alb.image = _tex(surf + "_albedo", False)
    vcol = nt.nodes.new("ShaderNodeVertexColor"); vcol.layer_name = "Col"
    mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    nt.links.new(alb.outputs["Color"], mix.inputs[6])
    nt.links.new(vcol.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    nrm = nt.nodes.new("ShaderNodeTexImage"); nrm.image = _tex(surf + "_normal", True)
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(nrm.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    orm = nt.nodes.new("ShaderNodeTexImage"); orm.image = _tex(surf + "_orm", True)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Specular IOR Level"].default_value = 0.35 if finish in ("gloss", "shine", "metal") else 0.2
    if finish == "glass":    # see-through frosted glass: glTF alphaMode BLEND (Godot imports it as transparent)
        bsdf.inputs["Alpha"].default_value = 0.42
        for attr, val in (("blend_method", "BLEND"), ("surface_render_method", "BLENDED")):
            if hasattr(m, attr):
                try:
                    setattr(m, attr, val)
                except Exception:
                    pass
    if emis:
        c = _lin(PAL[col][1] if col.endswith("_g") else PAL[col][0])   # gradient gems glow in their deep colour (faint inner glow)
        bsdf.inputs["Emission Color"].default_value = (c[0], c[1], c[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emis
    return m


def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def export(model, relpath):
    """Build `model` and export it to assets/custom/<relpath>.glb. Returns tri count."""
    clear_scene()
    objs = model.build()
    path = os.path.join(CUSTOM, relpath + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_apply=True, export_texcoords=True, export_normals=True,
                              export_materials="EXPORT", export_image_format="AUTO", export_keep_originals=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_extras=False, export_cameras=False, export_lights=False, export_animations=False)
    fix_glb_image_uri(path)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs)
    print(f"  exported {relpath}.glb  tris={tris}")
    return tris


def fix_glb_image_uri(path):
    """Blender writes both 'uri' and 'bufferView' for kept-original images; keep only the shared uri
    and drop the embedded copy so every model references assets/custom/palette.png."""
    import json, struct
    d = open(path, "rb").read()
    jlen = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + jlen])
    bin_chunk = d[20 + jlen:]
    changed = False
    drop = set()
    for im in j.get("images", []):
        if "uri" in im and "bufferView" in im:
            drop.add(im.pop("bufferView"))
            changed = True
    if not changed:
        return
    # rebuild binary chunk without the dropped bufferViews
    blen = struct.unpack("<I", bin_chunk[0:4])[0]
    blob = bin_chunk[8:8 + blen]
    new_blob = bytearray()
    remap = {}
    views = []
    for i, bv in enumerate(j["bufferViews"]):
        if i in drop:
            continue
        off = bv.get("byteOffset", 0)
        data = blob[off:off + bv["byteLength"]]
        while len(new_blob) % 4:
            new_blob += b"\0"
        bv = dict(bv)
        bv["byteOffset"] = len(new_blob)
        new_blob += data
        remap[i] = len(views)
        views.append(bv)
    j["bufferViews"] = views
    for acc in j.get("accessors", []):
        if "bufferView" in acc:
            acc["bufferView"] = remap[acc["bufferView"]]
    while len(new_blob) % 4:
        new_blob += b"\0"
    j["buffers"][0]["byteLength"] = len(new_blob)
    js = json.dumps(j, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    total = 12 + 8 + len(js) + 8 + len(new_blob)
    out = struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(js), 0x4E4F534A) + js + \
        struct.pack("<II", len(new_blob), 0x004E4942) + bytes(new_blob)
    open(path, "wb").write(out)
