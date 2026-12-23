"""Housing kit / starter prop QA: per GLB, report open-mesh edges and floating parts, and render a 3-view sheet
(top, 3/4, below) textured like Godot (hmat). usage:
  source /home/claude/tools/bpyenv/bin/activate && python tools/housing/qa_pieces.py out_prefix [name ...]
Writes <out_prefix>_top.png (top views of every piece, the AD sheet), <out_prefix>_3views.png (rows = pieces), and prints
[qa] lines: name, tris, loose parts, open boundary edges, floating parts (no part within 1 cm below/around them, above the floor).
"""
import bpy, bmesh, sys, os, math
from mathutils import Vector
sys.path.insert(0, os.path.dirname(__file__))
from hkit import OUT
import hmat

args = [a for a in sys.argv[1:]]
prefix = args.pop(0)
DEFAULT = ["furn_bed", "furn_table", "furn_chair", "furn_lamp", "furn_dresser", "furn_armchair", "decor_bedside", "decor_basket",
           "decor_plant", "decor_curtains", "decor_clock", "decor_shelf_books", "decor_herbs", "decor_frame_a", "decor_frame_b",
           "decor_rug", "decor_hydrangea_blue", "decor_hydrangea_pink", "fireplace", "door_leaf", "porch_light"]
names = args or DEFAULT


def analyse(objs):
    bm = bmesh.new()
    for o in objs:
        if o.type != "MESH":
            continue
        tmp = bmesh.new(); tmp.from_mesh(o.data); tmp.transform(o.matrix_world)
        m = bpy.data.meshes.new("t"); tmp.to_mesh(m); tmp.free()
        bm.from_mesh(m); bpy.data.meshes.remove(m)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    tris = sum(len(f.verts) - 2 for f in bm.faces)
    open_edges = sum(1 for e in bm.edges if len(e.link_faces) == 1)
    # loose parts
    bm.verts.ensure_lookup_table()
    seen, parts = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, comp = [v], []
        seen.add(v.index)
        while stack:
            a = stack.pop(); comp.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b.index not in seen:
                    seen.add(b.index); stack.append(b)
        mn = Vector((min(c.co.x for c in comp), min(c.co.y for c in comp), min(c.co.z for c in comp)))
        mx = Vector((max(c.co.x for c in comp), max(c.co.y for c in comp), max(c.co.z for c in comp)))
        parts.append((mn, mx, len(comp)))
    floor_z = min(p[0].z for p in parts) if parts else 0.0
    floating = 0
    eps = 0.012
    for i, (mn, mx, n) in enumerate(parts):
        if mn.z <= floor_z + eps:
            continue
        touch = False
        for j, (mn2, mx2, _) in enumerate(parts):
            if i == j:
                continue
            if all(mn[k] - eps <= mx2[k] and mn2[k] - eps <= mx[k] for k in range(3)):
                touch = True
                break
        if not touch:
            floating += 1
    bm.free()
    return tris, len(parts), open_edges, floating


def load(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, name + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.type == "MESH":
            for s in o.material_slots:
                if s.material:
                    s.material = hmat.tinted_mat(0, s.material.name)
    return new


def bounds(objs):
    mn = Vector((1e9,) * 3); mx = -mn
    for o in objs:
        if o.type != "MESH":
            continue
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    return mn, mx


bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.samples = 16; sc.cycles.use_denoising = False
sc.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.92, 0.9, 0.86, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
bpy.ops.object.light_add(type="SUN"); sun = bpy.context.active_object; sun.data.energy = 3.0
sun.rotation_euler = (math.radians(35), 0, math.radians(150))
cd = bpy.data.cameras.new("c"); cd.type = "ORTHO"
cam = bpy.data.objects.new("c", cd); sc.collection.objects.link(cam); sc.camera = cam
CELL = 300
sc.render.resolution_x = sc.render.resolution_y = CELL
tiles = {}
report = []
tmpdir = "/tmp/qa_tiles"; os.makedirs(tmpdir, exist_ok=True)
for name in names:
    objs = load(name)
    t, parts, open_e, floating = analyse(objs)
    report.append((name, t, parts, open_e, floating))
    print("[qa] %-22s tris=%6d parts=%3d open_edges=%4d floating=%d" % (name, t, parts, open_e, floating))
    mn, mx = bounds(objs)
    c = (mn + mx) / 2
    size = max((mx - mn).x, (mx - mn).y, (mx - mn).z)
    cd.ortho_scale = size * 1.25
    # 3/4 from the piece's front: wall decor and kit pieces face Godot -Z (Blender +Y); flipped furniture faces Godot +Z
    fy = -1.0 if name in ("furn_chair", "furn_dresser", "furn_armchair", "furn_bed", "furn_table", "furn_lamp") else 1.0
    views = {"top": ((0, 0, 1), 0.0), "34": ((-0.9, fy, 0.75), 0.0), "below": ((0.35, -0.25 * fy, -1), 0.0)}
    for vk, (d, _) in views.items():
        dv = Vector(d).normalized()
        cam.location = c + dv * size * 3
        cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y" if vk != "top" else "Y").to_euler()
        if vk == "top":
            cam.rotation_euler = (0, 0, 0)
        path = os.path.join(tmpdir, "%s_%s.png" % (name, vk))
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)
        tiles[(name, vk)] = path
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)

import subprocess, json
json.dump({"tiles": {"%s|%s" % k: v for k, v in tiles.items()}, "names": names, "report": report}, open(prefix + "_tiles.json", "w"))
print("[qa] tiles ->", prefix + "_tiles.json")
