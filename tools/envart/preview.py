"""Quick Cycles contact sheet of environment GLBs (no Godot needed).
python tools/envart/preview.py out.png file1.glb file2.glb ...  [--res 900x500] [--samples 12] [--cam front|side|top]
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector

args = sys.argv[1:]
res = (960, 540)
samples = 10
cam_mode = "front"
files = []
out = args[0]
i = 1
while i < len(args):
    if args[i] == "--res":
        res = tuple(int(x) for x in args[i + 1].split("x")); i += 2
    elif args[i] == "--samples":
        samples = int(args[i + 1]); i += 2
    elif args[i] == "--cam":
        cam_mode = args[i + 1]; i += 2
    else:
        files.append(args[i]); i += 1

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
x = 0.0
maxh = 1.0
for f in files:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f)
    new = [o for o in bpy.data.objects if o not in before]
    mn = Vector((1e9, 1e9, 1e9)); mx = -mn
    for o in new:
        if o.type == "MESH":
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    roots = [o for o in new if o.parent is None]
    dx = x - mn.x
    for o in roots:
        o.location.x += dx
    x += (mx.x - mn.x) + 1.0
    maxh = max(maxh, mx.z - mn.z)
# knight for scale
kn = "/home/claude/hearthvale/assets/kaykit/characters/Knight.glb"
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=kn)
for o in [o for o in bpy.data.objects if o not in before]:
    if any(k in o.name for k in ("Sword", "Shield", "Icosphere", "Helmet", "Cape")):
        o.hide_render = True
    if o.parent is None:
        o.location.x -= 1.2
# ground
bpy.ops.mesh.primitive_plane_add(size=400)
g = bpy.context.object
gm = bpy.data.materials.new("ground"); gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.2, 0.42, 0.1, 1)
g.data.materials.append(gm)
# light + world
sun = bpy.data.lights.new("sun", "SUN"); sun.energy = 3.2; sun.color = (1.0, 0.9, 0.78); sun.angle = math.radians(6)
so = bpy.data.objects.new("sun", sun); sc.collection.objects.link(so)
so.rotation_euler = (math.radians(50), 0, math.radians(-35))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.72, 0.95, 1)
w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
# camera
cam = bpy.data.cameras.new("cam"); cam.lens = 40
co = bpy.data.objects.new("cam", cam); sc.collection.objects.link(co); sc.camera = co
cx = (x - 1.0 - 1.2) / 2
span = max(x + 1.2, maxh * 1.6)
dist = span * 0.95 + 2
target = Vector((cx, 0, maxh * 0.4))
d = {"front": Vector((0.2, 1.0, 0.38)), "side": Vector((1.0, 0.6, 0.4)), "top": Vector((0.3, 0.6, 1.0)),
     "back": Vector((-0.2, -1.0, 0.38))}[cam_mode].normalized()
co.location = target + d * dist
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = samples
sc.cycles.use_denoising = True
sc.render.resolution_x, sc.render.resolution_y = res
sc.render.film_transparent = False
sc.view_settings.view_transform = "AgX"
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("[preview] saved", out)
