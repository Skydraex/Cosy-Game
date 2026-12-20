"""Quick Cycles preview of critters (no Godot needed).
python tools/wildlife/preview.py out.png name1 name2 ...   (default: all)
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector
import gen_wildlife as G
from wl_lib import clear_scene

out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/wl/preview.png"
names = sys.argv[2:] or [n for n in G.ALL if n != "lily_pad"]
clear_scene()
x = 0.0
for n in names:
    root, objs = G.ALL[n]().build()
    s = 1.0
    root.location = (x, 0, 0)
    root.rotation_euler = (0, 0, math.radians(155))
    w = 1.1 if n == "deer" else (0.8 if n in ("fox", "duck_male", "duck_female") else 0.5)
    x += w
# ground
bpy.ops.mesh.primitive_plane_add(size=60, location=(x / 2, 0, 0))
g = bpy.context.active_object
gm = bpy.data.materials.new("ground")
gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.35, 0.55, 0.25, 1)
g.data.materials.append(gm)
# light + camera
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3.5
sun.rotation_euler = (math.radians(50), 0, math.radians(30))
bpy.context.scene.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
bpy.context.scene.collection.objects.link(cam)
cx = (x - 0.5) / 2
cam.data.type = "ORTHO"
cam.data.ortho_scale = max(1.2, x * 1.02)
vh = cam.data.ortho_scale * 700 / 1600
cam.location = (cx, -6, vh / 2 - 0.03 + 6 * math.tan(math.radians(6)))
cam.rotation_euler = (math.radians(84), 0, 0)
bpy.context.scene.camera = cam
w = bpy.data.worlds.new("w")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.85, 1.0, 1)
w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
bpy.context.scene.world = w
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.samples = 24
sc.cycles.device = "CPU"
sc.render.resolution_x = 1600
sc.render.resolution_y = 700
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("preview ->", out)
