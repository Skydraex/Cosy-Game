"""Cycles contact sheet of interior fixtures with a 1.86 m reference figure.
usage: python tools/interiors/sheet.py out.png name [name ...]   (names of assets/custom/interiors/*.glb, placed in a row)"""
import bpy, sys, os, math
from mathutils import Vector
HERE = os.path.dirname(__file__)
sys.path.insert(0, os.path.join(HERE, "..", "housing"))
import hkit, hmat
DIR = os.path.join(hkit.ROOT, "assets", "custom", "interiors")
out = sys.argv[1]
names = [a for a in sys.argv[2:] if not a.startswith("-")]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
x = 0.0
rows = [names[:len(names) // 2 + len(names) % 2], names[len(names) // 2 + len(names) % 2:]] if len(names) > 5 else [names]
maxx = 0.0
for ri, row in enumerate(rows):
    x = 0.0
    for name in row:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(DIR, name + ".glb"))
        new = [o for o in bpy.data.objects if o not in before]
        xs = [(o.matrix_world @ Vector(c)).x for o in new if o.type == "MESH" for c in o.bound_box]
        w = max(xs) - min(xs)
        hang = name in ("chandelier", "lantern", "pot_rack")
        for o in new:
            if o.parent is None:   # fronts face Godot -Z = Blender +Y: turn them to the camera (which sits at -Y)
                o.rotation_mode = "XYZ"
                o.rotation_euler = (o.rotation_euler[0], o.rotation_euler[1], math.pi)
                o.location = (x + max(xs), ri * 3.2, 3.0 if hang else 0)
            if o.type == "MESH":
                for s in o.material_slots:
                    if s.material:
                        s.material = hmat.tinted_mat(0, s.material.name)
        x += w + 0.5
    maxx = max(maxx, x)
    # 1.86 m figure
    bpy.ops.mesh.primitive_cylinder_add(radius=0.2, depth=1.56, location=(x + 0.3, ri * 3.2, 0.78))
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.16, location=(x + 0.3, ri * 3.2, 1.7))
    maxx = max(maxx, x + 0.6)
for (loc, rot, col) in (((0, 9.0, 0), (math.radians(90), 0, 0), (0.86, 0.78, 0.66, 1)), ((0, 0, 0), (0, 0, 0), (0.5, 0.36, 0.24, 1))):
    bpy.ops.mesh.primitive_plane_add(size=60, location=loc)
    o = bpy.context.active_object
    o.rotation_euler = rot
    m = bpy.data.materials.new("m"); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = col
    o.data.materials.append(m)
bpy.ops.object.light_add(type="SUN"); s = bpy.context.active_object; s.data.energy = 3.2
s.rotation_euler = (math.radians(55), 0, math.radians(200))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.85, 0.8, 0.75, 1)
cd = bpy.data.cameras.new("c"); cd.lens = 35
cam = bpy.data.objects.new("c", cd); sc.collection.objects.link(cam); sc.camera = cam
depth = (len(rows) - 1) * 3.2
dist = max(maxx * 0.75, 5.0) + depth
cam.location = (maxx / 2, -dist, 2.2 + dist * 0.28)
cam.rotation_euler = (Vector((maxx / 2, depth / 2, 1.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"; sc.cycles.samples = 16; sc.cycles.use_denoising = False
sc.render.resolution_x, sc.render.resolution_y = 1500, 800
sc.view_settings.view_transform = "Standard"
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("[sheet] wrote", out)
