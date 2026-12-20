"""Hearthvale wildlife modelling library (bpy 4.2, headless).

Critters are built from soft, smooth primitives (subdivided spheres, lathed teardrops, tubes) with
per-vertex colours (no texture), then exported as GLB with a small node hierarchy so the game can
animate parts procedurally:  Body -> Head -> EarL/EarR, Body -> LegFL..., WingL/WingR, Tail, ...
Each part's object origin sits on its joint (pivot), so rotating the node swings it naturally.

Blender space: +Z up, the critter FACES +Y (glTF export turns this into Godot -Z), origin at the feet.
Units are metres in game scale (a player is ~1.9 m).
"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix, Euler

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "custom", "wildlife")


def hexc(h):
    h = h.lstrip("#")
    return Vector([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def srgb_to_lin(c):
    return Vector([(x / 12.92) if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c])


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return a * (1 - t) + b * t


def smooth01(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ geometry (all return bmesh)
def xf(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    if not isinstance(scale, (tuple, list)):
        scale = (scale, scale, scale)
    m = Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4() \
        @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def lathe(profile, segs=16, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    """Revolve [(radius, z)...] bottom->top around Z; r==0 ends become poles."""
    bm = bmesh.new()
    rings = []
    for (r, z) in profile:
        if r <= 1e-6:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * i / segs), r * math.sin(2 * math.pi * i / segs), z)) for i in range(segs)])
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


def ball(r=1.0, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), segs=None, rings=None):
    """Smooth UV sphere (radius r, scaled per axis). Resolution adapts to size unless given."""
    if segs is None:
        size = r * max(scale)
        segs, rings = (16, 10) if size > 0.06 else ((12, 8) if size > 0.025 else (8, 6))
    prof = []
    for i in range(rings + 1):
        a = -math.pi / 2 + math.pi * i / rings
        prof.append((r * math.cos(a) if 0 < i < rings else 0.0, r * math.sin(a)))
    bm = lathe(prof, segs)
    return xf(bm, loc=loc, rot=rot, scale=scale)


def egg(rx, ry, rz, loc=(0, 0, 0), rot=(0, 0, 0), fat_front=0.0, fat_bottom=0.0, segs=None, rings=None):
    """Ellipsoid with soft asymmetry: fat_front > 0 makes the +Y end rounder/bigger (pear body),
    fat_bottom > 0 makes the lower half heavier (sitting critter)."""
    if segs is None:
        size = max(rx, ry, rz)
        segs, rings = (18, 12) if size > 0.06 else ((12, 8) if size > 0.025 else (8, 6))
    bm = ball(1.0, segs=segs, rings=rings)
    for v in bm.verts:
        x, y, z = v.co
        k = (1.0 + fat_front * y) * (1.0 + fat_bottom * (-z))
        v.co = Vector((x * rx * k, y * ry, z * rz * (1.0 + fat_front * y)))
    return xf(bm, loc=loc, rot=rot)


def catmull(points, radii, sub=4):
    """Smoothly resample a polyline (Catmull-Rom) and its radii."""
    P = [Vector(p) for p in points]
    if len(P) < 3:
        return P, list(radii)
    ext = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    R = [radii[0]] + list(radii) + [radii[-1]]
    out, rad = [], []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for k in range(sub):
            t = k / sub
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
            rad.append(R[i] + (R[i + 1] - R[i]) * (t * t * (3 - 2 * t)))
    out.append(P[-1])
    rad.append(radii[-1])
    return out, rad


def tube(points, radii, segs=10, cap=True, smooth=0):
    """Tube along a polyline with per-point radius; ends capped with little domes.
    smooth=N resamples the path with Catmull-Rom (N sub-steps per span) for soft curves."""
    bm = bmesh.new()
    if smooth:
        points, radii = catmull(points, radii, smooth)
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
        r = radii[i]
        rings.append([bm.verts.new(p + (n * math.cos(2 * math.pi * k / segs) + b * math.sin(2 * math.pi * k / segs)) * r) for k in range(segs)])
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    if cap:
        d0 = (pts[0] - pts[1]).normalized()
        d1 = (pts[-1] - pts[-2]).normalized()
        for ring, p, d, r in ((rings[0], pts[0], d0, radii[0]), (rings[-1], pts[-1], d1, radii[-1])):
            mid = [bm.verts.new(v.co + d * r * 0.55 + (p - v.co) * 0.3) for v in ring]
            tip = bm.verts.new(p + d * r * 0.85)
            for k in range(segs):
                bm.faces.new((ring[k], ring[(k + 1) % segs], mid[(k + 1) % segs], mid[k]))
                bm.faces.new((mid[k], mid[(k + 1) % segs], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def flat_leaf(length, width, thick=0.01, segs=8, curl=0.0, loc=(0, 0, 0), rot=(0, 0, 0)):
    """Soft leaf/feather/ear blade along +Z (length), width along X, slight thickness along Y,
    curling toward +Y by `curl` (metres at the tip)."""
    bm = bmesh.new()
    rows = []
    for i in range(segs + 1):
        t = i / segs
        w = width * 0.5 * (math.sin(math.pi * (0.08 + 0.92 * t)) ** 0.7) if i < segs else 0.0
        z = length * t
        y = curl * t * t
        rows.append([bm.verts.new((-w, y - thick * 0.5 * (1 - t * 0.5), z)), bm.verts.new((0, y + thick * 0.6, z)),
                     bm.verts.new((w, y - thick * 0.5 * (1 - t * 0.5), z)), bm.verts.new((0, y - thick * 1.2, z))])
    for a, b in zip(rows[:-1], rows[1:]):
        for j in range(4):
            vs = [a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]]
            try:
                bm.faces.new(vs)
            except ValueError:
                pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bm.faces.new(list(reversed(rows[0]))) if len(set(rows[0])) == 4 else None
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return xf(bm, loc=loc, rot=rot)


def patch(r, loc, center, flat=0.3, segs=None):
    """Flattened ball lying on a surface: its thin axis points from `center` to `loc` (blush, spots)."""
    sg = segs or 10
    bm = ball(1.0, segs=sg, rings=sg // 2 + 1)
    xf(bm, scale=(r, r, r * flat))
    n = (Vector(loc) - Vector(center)).normalized()
    rot = Vector((0, 0, 1)).rotation_difference(n).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(loc)) @ rot, verts=bm.verts)
    return bm


def disc(r, thick, loc=(0, 0, 0), rot=(0, 0, 0), segs=14):
    return lathe([(0, -thick / 2), (r * 0.9, -thick / 2), (r, 0), (r * 0.9, thick / 2), (0, thick / 2)], segs, loc=loc, rot=rot)


def spikes(bm_target_center, rx, ry, rz, n, length, base_r, seed=1, zmin=-0.1, yfront=1.0, loc=(0, 0, 0)):
    """Cone spikes sticking out of an ellipsoid surface (hedgehog). Returns one bmesh."""
    rnd = random.Random(seed)
    out = bmesh.new()
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(n * 3):
        yv = 1 - (i / float(n * 3 - 1)) * 2
        rad = math.sqrt(max(0.0, 1 - yv * yv))
        th = golden * i
        d = Vector((math.cos(th) * rad, math.sin(th) * rad, yv))  # unit sphere
        if d.z < zmin or d.y > yfront:
            continue
        p = Vector((d.x * rx, d.y * ry, d.z * rz)) + Vector(bm_target_center)
        nrm = Vector((d.x / rx, d.y / ry, d.z / rz)).normalized()
        nrm = (nrm + Vector((0, -0.55, 0.15))).normalized()  # sweep backwards
        ln = length * rnd.uniform(0.8, 1.15)
        c = lathe([(base_r, 0), (base_r * 0.55, ln * 0.55), (0, ln)], 5)
        rotq = Vector((0, 0, 1)).rotation_difference(nrm).to_matrix().to_4x4()
        bmesh.ops.transform(c, matrix=Matrix.Translation(p - nrm * base_r * 0.6) @ rotq, verts=c.verts)
        tmp = bpy.data.meshes.new("tmp")
        c.to_mesh(tmp)
        out.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        c.free()
    return xf(out, loc=loc)


# ------------------------------------------------------------------ colouring
def solid(c):
    c = hexc(c) if isinstance(c, str) else Vector(c)
    return lambda co, n: c


def grad(top, bot, z0, z1):
    a, b = hexc(top), hexc(bot)
    return lambda co, n: mix(b, a, smooth01((co.z - z0) / max(1e-6, z1 - z0)))


def belly(main_top, main_bot, belly_col, z0, z1, axis_fn, soft=0.04):
    """Main fur gradient; where axis_fn(co) < 0 blend to belly colour (soft edge)."""
    a, b, c = hexc(main_top), hexc(main_bot), hexc(belly_col)

    def f(co, n):
        base = mix(b, a, smooth01((co.z - z0) / max(1e-6, z1 - z0)))
        k = smooth01(0.5 - axis_fn(co) / soft)
        return mix(base, c, k)
    return f


# ------------------------------------------------------------------ assembly
class Critter:
    """Collects parts grouped into named nodes, with pivots and parents."""

    def __init__(self, name):
        self.name = name
        self.parts = {}      # group -> list of (bm, colfn, mat)
        self.pivots = {"Body": Vector((0, 0, 0))}
        self.parents = {}

    def node(self, group, pivot, parent="Body"):
        self.pivots[group] = Vector(pivot)
        if group != "Body":
            self.parents[group] = parent
        return group

    def add(self, group, bm, col, mat="fur"):
        if isinstance(col, str):
            col = solid(col)
        self.parts.setdefault(group, []).append((bm, col, mat))
        return bm

    def build(self):
        objs = {}
        for g, plist in self.parts.items():
            out = bmesh.new()
            cl = out.loops.layers.color.new("Col")
            mats = []
            for bm, colfn, mat in plist:
                bm.normal_update()
                if mat not in mats:
                    mats.append(mat)
                mi = mats.index(mat)
                vmap = {v: out.verts.new(v.co) for v in bm.verts}
                for f in bm.faces:
                    try:
                        nf = out.faces.new([vmap[v] for v in f.verts])
                    except ValueError:
                        continue
                    nf.smooth = True
                    nf.material_index = mi
                    for ls, ld in zip(f.loops, nf.loops):
                        # byte colour layer: Blender stores sRGB and the glTF exporter linearises it
                        c = colfn(ls.vert.co, ls.vert.normal)
                        ld[cl] = (c[0], c[1], c[2], 1.0)
                bm.free()
            me = bpy.data.meshes.new(g)
            out.to_mesh(me)
            out.free()
            for m in mats:
                me.materials.append(material(m))
            ob = bpy.data.objects.new(g if g != "Body" else "Body", me)
            bpy.context.scene.collection.objects.link(ob)
            pv = self.pivots.get(g, Vector((0, 0, 0)))
            me.transform(Matrix.Translation(-pv))
            ob.location = pv
            objs[g] = ob
        # empty nodes (pivots without geometry) become empties
        for g in self.pivots:
            if g not in objs:
                e = bpy.data.objects.new(g, None)
                bpy.context.scene.collection.objects.link(e)
                e.location = self.pivots[g]
                objs[g] = e
        root = bpy.data.objects.new(self.name, None)
        bpy.context.scene.collection.objects.link(root)
        for g, ob in objs.items():
            par = objs[self.parents[g]] if g in self.parents else root
            world = ob.matrix_world.copy()
            ob.parent = par
            ob.matrix_parent_inverse = Matrix.Identity(4)
            ob.location = self.pivots[g] - (self.pivots[self.parents[g]] if g in self.parents else Vector((0, 0, 0)))
        return root, list(objs.values())


_MATS = {}


def material(kind):
    """'fur' matte, 'gloss' (eyes, noses, beaks), 'soft' (inner ears, blush; slightly translucent look)."""
    name = "wl_" + kind
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = {"fur": 0.9, "gloss": 0.2, "soft": 0.7, "glow": 0.5}[kind]
    if kind == "glow":
        nt.links.new(attr.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 2.0
    return m


def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def export(critter, relname):
    clear_scene()
    root, objs = critter.build()
    path = os.path.join(OUT, relname + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = root
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_apply=True, export_normals=True, export_materials="EXPORT",
                              export_vertex_color="ACTIVE", export_texcoords=False,
                              export_extras=False, export_cameras=False, export_lights=False, export_animations=False)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs if o.type == "MESH")
    print(f"  exported wildlife/{relname}.glb  tris={tris}")
    return tris
