"""Cycles contact sheet of the decor pieces (textured like Godot). usage: python tools/housing/decor_sheet.py out.png"""
import bpy, sys, os, math
from mathutils import Vector
sys.path.insert(0, os.path.dirname(__file__))
from hkit import OUT
import hmat
out = sys.argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
items = [("decor_shelf_books", -2.4, 0), ("decor_herbs", -1.2, 0), ("decor_frame_a", -0.3, 0), ("decor_frame_b", 0.55, 0),
         ("decor_rug", 2.3, 1.0), ("decor_hydrangea_blue", -1.6, 1.6), ("decor_hydrangea_pink", -0.4, 1.6)]
if "--furn" in sys.argv:
    items = [("furn_bed", -2.7, 1.3), ("furn_table", -1.1, 0.8), ("furn_chair", -0.15, 0.8), ("furn_lamp", 0.7, 0.8),
             ("furn_dresser", 1.75, 0.8), ("furn_armchair", 3.0, 0.9)]
if "--clutter" in sys.argv:
    items = [("decor_curtains", -2.6, 0), ("decor_clock", -1.45, 0), ("decor_frame_a", -0.55, 0), ("decor_frame_b", 0.35, 0),
             ("decor_plant", 1.3, 0.7), ("decor_basket", 2.2, 0.9), ("decor_bedside", 3.0, 0.9), ("decor_rug", -0.6, 2.2)]
if "--wagon" in sys.argv:
    items = [("prop_merchant_wagon", 0.0, 1.3)]
for name, x, z in items:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, name + ".glb"))
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.parent is None:
            o.location = (x, z, 0)
            if name in ("furn_chair", "furn_dresser", "furn_armchair", "prop_merchant_wagon"):   # these face +Z (KayKit convention): turn to camera
                o.rotation_mode = "XYZ"
                o.rotation_euler = (o.rotation_euler[0], o.rotation_euler[1], math.pi)
        if o.type == "MESH":
            for s in o.material_slots:
                if s.material:
                    s.material = hmat.tinted_mat(0, s.material.name)
bpy.ops.mesh.primitive_plane_add(size=20, location=(0, -0.01, 0))
wall = bpy.context.active_object
wall.rotation_euler = (math.radians(90), 0, 0)
wm = bpy.data.materials.new("w"); wm.use_nodes = True
wm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.8, 0.72, 0.6, 1)
wall.data.materials.append(wm)
bpy.ops.mesh.primitive_plane_add(size=20, location=(0, 0, 0))
fl = bpy.context.active_object
fm = bpy.data.materials.new("f"); fm.use_nodes = True
fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.45, 0.3, 0.18, 1)
fl.data.materials.append(fm)
bpy.ops.object.light_add(type="SUN"); s = bpy.context.active_object; s.data.energy = 3.5
s.rotation_euler = (math.radians(50), 0, math.radians(155))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.8, 0.82, 0.9, 1)
cd = bpy.data.cameras.new("c"); cd.lens = 32
cam = bpy.data.objects.new("c", cd); sc.collection.objects.link(cam); sc.camera = cam
cam.location = (0.0, 6.2, 2.6) if "--wagon" not in sys.argv else (3.2, 8.6, 3.4)
cam.rotation_euler = (Vector((0.0, 0.8, 1.1) if "--wagon" not in sys.argv else (0.0, 1.3, 1.9)) - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"; sc.cycles.samples = 20; sc.cycles.use_denoising = True
sc.render.resolution_x, sc.render.resolution_y = 1200, 650
sc.view_settings.view_transform = "Standard"
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("[sheet] wrote", out)
