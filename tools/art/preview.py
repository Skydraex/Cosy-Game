"""Render a contact sheet of GLB/glTF models with Cycles (CPU).
usage: python tools/art/preview.py out.png [--fit] [--cols N] [--yaw DEG] [--size 1400x900] [--view front|top|side] files...
Models are laid out left->right in a grid; --fit normalises each to its cell, otherwise real scale.
"""
import bpy, sys, os, math
from mathutils import Vector, Matrix

argv = sys.argv[1:]
out = argv.pop(0)
fit = "--fit" in argv
cols = 6
size = (1400, 900)
view = "front"
yaw = None
files = []
i = 0
while i < len(argv):
    a = argv[i]
    if a == "--fit":
        pass
    elif a == "--cols":
        cols = int(argv[i + 1]); i += 1
    elif a == "--size":
        size = tuple(int(x) for x in argv[i + 1].split("x")); i += 1
    elif a == "--yaw":
        yaw = float(argv[i + 1]); i += 1
    elif a == "--view":
        view = argv[i + 1]; i += 1
    else:
        files.append(a)
    i += 1

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
groups = []
for f in files:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f)
    new = [o for o in bpy.data.objects if o not in before]
    roots = [o for o in new if o.parent is None or o.parent not in new]
    meshes = [o for o in new if o.type == "MESH"]
    # hide KayKit weapon meshes on characters
    for o in meshes:
        if any(k in o.name for k in ("Shield", "Sword", "Icosphere", "Axe", "Staff", "Wand", "Crossbow", "Dagger", "Book", "Mug")):
            o.hide_render = True
    groups.append((os.path.basename(f), roots, [m for m in meshes if not m.hide_render]))

bpy.context.view_layer.update()

# show vertex colours (COLOR_0 multiplies base colour per glTF; Blender's importer doesn't wire it)
for mat in bpy.data.materials:
    if not mat.use_nodes or getattr(mat, "_hv_done", False):
        continue
    nt = mat.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if not bsdf or not bsdf.inputs["Base Color"].is_linked:
        continue
    src = bsdf.inputs["Base Color"].links[0].from_socket
    if src.node.type == "MIX":
        continue
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Color"
    mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    nt.links.new(src, mix.inputs[6]); nt.links.new(vc.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])


def bounds(meshes):
    dg = bpy.context.evaluated_depsgraph_get()
    mn = Vector((1e9,) * 3); mx = -mn
    for o in meshes:
        e = o.evaluated_get(dg)
        me = e.to_mesh()
        for v in me.vertices:
            w = o.matrix_world @ v.co
            mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
        e.to_mesh_clear()
    return mn, mx


infos = []
for name, roots, meshes in groups:
    mn, mx = bounds(meshes)
    infos.append((name, roots, meshes, mn, mx))
cell = max(max((mx - mn).x, (mx - mn).y, (mx - mn).z) for _, _, _, mn, mx in infos) * 1.25 if not fit else 1.0
for idx, (name, roots, meshes, mn, mx) in enumerate(infos):
    r, c = divmod(idx, cols)
    ext = max((mx - mn).x, (mx - mn).y, (mx - mn).z)
    s = (0.8 / ext) if fit else 1.0
    centre = Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
    for ro in roots:
        ro.matrix_world = Matrix.Translation(Vector((-c * cell, r * cell * 1.5, 0))) @ Matrix.Rotation(math.radians(yaw if yaw is not None else (-30 if view == 'front' else 0)), 4, 'Z') @ Matrix.Scale(s, 4) @ Matrix.Translation(-centre) @ ro.matrix_world
    t = bpy.data.curves.new("lbl", "FONT"); t.body = name.replace(".glb", "").replace(".gltf", ""); t.size = cell * 0.07
    t.align_x = "CENTER"
    to = bpy.data.objects.new("lbl", t); sc.collection.objects.link(to)
    to.location = (-c * cell, r * cell * 1.5 + cell * 0.5, 0.001); to.rotation_euler = (0, 0, math.pi)
    lm = bpy.data.materials.new("lblm"); lm.use_nodes = True
    lm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.05, 0.05, 0.05, 1)
    t.materials.append(lm)

rows = (len(infos) + cols - 1) // cols
# ground
bpy.ops.mesh.primitive_plane_add(size=1)
g = bpy.context.object
g.scale = (cols * cell * 3, rows * cell * 3, 1)
g.location = (-(cols - 1) * cell / 2, (rows - 1) * cell / 2, 0)
gm = bpy.data.materials.new("ground"); gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.62, 0.6, 0.55, 1)
g.data.materials.append(gm)

# camera: ortho, 3/4 from the front (+Y side), looking down
cam = bpy.data.cameras.new("cam"); cam.type = "ORTHO"
co = bpy.data.objects.new("cam", cam); sc.collection.objects.link(co); sc.camera = co
ctr = Vector((-(cols - 1) * cell / 2, (rows - 1) * cell * 0.75 + cell * 0.2, cell * 0.25))
if view == "top":
    d = Vector((0, 0.01, 1))
elif view == "side":
    d = Vector((1, 0.0, 0.25))
else:
    d = Vector((0.0, 1.0, 0.62))
co.location = ctr + d.normalized() * cell * 20
co.rotation_euler = (ctr - co.location).to_track_quat("-Z", "Y").to_euler()
aspect = size[0] / size[1]
cam.ortho_scale = max(cols * cell * 1.0, rows * cell * 1.25 * aspect)
cam.clip_end = cell * 100

sun = bpy.data.lights.new("sun", "SUN"); sun.energy = 3.2; sun.angle = math.radians(12)
so = bpy.data.objects.new("sun", sun); sc.collection.objects.link(so)
so.rotation_euler = (math.radians(-45), 0, math.radians(-30))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.82, 0.95, 1)
w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9

sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = int(os.environ.get("HV_SAMPLES", "10"))
sc.cycles.use_denoising = True
try:
    sc.cycles.denoiser = "OPENIMAGEDENOISE"
except Exception:
    pass
sc.cycles.max_bounces = 3
sc.view_settings.view_transform = "Standard"
sc.render.resolution_x, sc.render.resolution_y = size
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("wrote", out)
