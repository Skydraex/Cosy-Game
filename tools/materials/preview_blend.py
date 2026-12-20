"""Cycles material-ball preview of texture sets (Blender bpy, headless).

source /home/claude/tools/bpyenv/bin/activate
python tools/materials/preview_blend.py OUT.png [--cell 300] [--samples 16] [--cols 4] base1 base2 ...
  base = path prefix like assets/textures/wood/wood_planks_honey  (expects _albedo/_normal/_rough/_ao.png)
  append ":2" to a base to tile it 2x on the objects (e.g. for 0.5 m/tile sets), ":flat" to show a flat tile.
Each set is rendered as a rounded cube + sphere under warm key light, then composited with labels via Pillow
(Pillow from the system python is used through a subprocess so the bpy venv needs nothing extra).
"""
import sys, os, math, subprocess, json, tempfile
import bpy

args = sys.argv[1:]
out = args[0]
cell, samples, cols = 300, 16, 4
bases = []
i = 1
while i < len(args):
    a = args[i]
    if a == "--cell":
        cell = int(args[i + 1]); i += 2
    elif a == "--samples":
        samples = int(args[i + 1]); i += 2
    elif a == "--cols":
        cols = int(args[i + 1]); i += 2
    else:
        bases.append(a); i += 1

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = samples
sc.cycles.use_denoising = False
sc.cycles.max_bounces = 4
sc.render.resolution_x = cell
sc.render.resolution_y = cell
sc.render.film_transparent = False
try:
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Punchy"
except Exception:
    sc.view_settings.view_transform = "Filmic"

# world: soft sky
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
bg = w.node_tree.nodes["Background"]
bg.inputs[0].default_value = (0.62, 0.70, 0.85, 1); bg.inputs[1].default_value = 0.8

sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 4.6; sun.data.color = (1.0, 0.86, 0.68); sun.data.angle = math.radians(6)
sun.rotation_euler = (math.radians(50), 0, math.radians(35))
sc.collection.objects.link(sun)
fill = bpy.data.objects.new("fill", bpy.data.lights.new("fill", "AREA"))
fill.data.energy = 120; fill.data.size = 4; fill.data.color = (0.75, 0.85, 1.0)
fill.location = (-4, -2, 2); fill.rotation_euler = (math.radians(70), 0, math.radians(-60))
sc.collection.objects.link(fill)

# ground
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
g = bpy.context.object
gm = bpy.data.materials.new("ground"); gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.55, 0.45, 0.36, 1)
gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
g.data.materials.append(gm)

bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.05, 0.35, 0.5))
cube = bpy.context.object
uvl = cube.data.uv_layers.active.data
for poly in cube.data.polygons:
    nx, ny, nz = (abs(c) for c in poly.normal)
    for li in poly.loop_indices:
        co = cube.data.vertices[cube.data.loops[li].vertex_index].co
        if nz >= nx and nz >= ny:
            uv = (co.x + 0.5, co.y + 0.5)
        elif nx >= ny:
            uv = ((co.y if poly.normal.x > 0 else -co.y) + 0.5, co.z + 0.5)
        else:
            uv = ((-co.x if poly.normal.y > 0 else co.x) + 0.5, co.z + 0.5)
        uvl[li].uv = uv
bev = cube.modifiers.new("b", "BEVEL"); bev.width = 0.09; bev.segments = 5
bpy.ops.object.shade_smooth()
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.42, location=(0.55, -0.55, 0.42), segments=64, ring_count=32)
sph = bpy.context.object
for l in sph.data.uv_layers.active.data:
    l.uv = (l.uv[0] * 2.6, l.uv[1] * 1.3)
bpy.ops.object.shade_smooth()
bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0, 0, 0.01))
flat = bpy.context.object

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam); sc.camera = cam


def look_at(obj, target):
    from mathutils import Vector
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def make_mat(base, tile, tint=None):
    m = bpy.data.materials.new(os.path.basename(base)); m.use_nodes = True
    nt = m.node_tree; N = nt.nodes; L = nt.links
    p = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord"); mp = N.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (tile, tile, tile)
    L.new(tc.outputs["UV"], mp.inputs["Vector"])

    def img(k, color):
        path = f"{base}_{k}.png"
        t = N.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(os.path.abspath(path))
        t.image.colorspace_settings.name = "sRGB" if color else "Non-Color"
        L.new(mp.outputs["Vector"], t.inputs["Vector"])
        return t
    a = img("albedo", True); ao = img("ao", False); r = img("rough", False); n = img("normal", False)
    mul = N.new("ShaderNodeMixRGB"); mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 0.6
    L.new(a.outputs["Color"], mul.inputs[1]); L.new(ao.outputs["Color"], mul.inputs[2])
    if tint:
        tm = N.new("ShaderNodeMixRGB"); tm.blend_type = "MULTIPLY"; tm.inputs[0].default_value = 1.0
        h = tint.lstrip("#")
        srgb = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
        lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
        tm.inputs[2].default_value = (*lin, 1)
        L.new(mul.outputs[0], tm.inputs[1]); L.new(tm.outputs[0], p.inputs["Base Color"])
    else:
        L.new(mul.outputs[0], p.inputs["Base Color"])
    L.new(r.outputs["Color"], p.inputs["Roughness"])
    nm = N.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 1.0
    L.new(n.outputs["Color"], nm.inputs["Color"]); L.new(nm.outputs["Normal"], p.inputs["Normal"])
    if os.path.exists(f"{base}_metal.png"):
        mt = img("metal", False); L.new(mt.outputs["Color"], p.inputs["Metallic"])
    if os.path.exists(f"{base}_alpha.png"):
        al = img("alpha", False); L.new(al.outputs["Color"], p.inputs["Alpha"])
    return m


tmpdir = tempfile.mkdtemp()
shots = []
for idx, spec in enumerate(bases):
    parts = spec.split(":")
    base = parts[0]
    if not os.path.exists(base + "_albedo.png"):
        print("skip missing", base); continue
    tile = 1.0
    jp = base + ".json"
    if os.path.exists(jp):
        tm_ = json.load(open(jp))["tile_m"]
        tile = 1.0 / (tm_[0] if isinstance(tm_, list) else tm_)
    tint = None
    is_flat = "flat" in parts[1:]
    for p_ in parts[1:]:
        if p_.startswith("#"):
            tint = p_
            continue
        try:
            tile *= float(p_)
        except ValueError:
            pass
    m = make_mat(base, tile, tint)
    for o in (cube, sph, flat):
        o.data.materials.clear(); o.data.materials.append(m)
    cube.hide_render = is_flat; sph.hide_render = is_flat; flat.hide_render = not is_flat
    if is_flat:
        cam.location = (0, 0, 2.2); cam.rotation_euler = (0, 0, 0); cam.data.lens = 50
        flat.scale = (1, 1, 1)
    else:
        cam.location = (2.1, -2.3, 1.75); look_at(cam, (0.2, -0.1, 0.45)); cam.data.lens = 55
    f = os.path.join(tmpdir, f"{idx:03d}.png")
    sc.render.filepath = f
    bpy.ops.render.render(write_still=True)
    shots.append((os.path.basename(base) + (" x" + tint if tint else ""), f))
    print("rendered", base, flush=True)

code = r'''
import sys, json
from PIL import Image, ImageDraw
shots, out, cell, cols = json.loads(sys.argv[1]), sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
rows = (len(shots) + cols - 1) // cols
sheet = Image.new("RGB", (cols * cell, rows * (cell + 22)), (46, 38, 34))
d = ImageDraw.Draw(sheet)
for i, (name, f) in enumerate(shots):
    x, y = (i % cols) * cell, (i // cols) * (cell + 22)
    sheet.paste(Image.open(f).convert("RGB"), (x, y + 22))
    d.text((x + 6, y + 5), name, fill=(255, 236, 200))
sheet.save(out)
'''
subprocess.run(["/usr/local/bin/python3", "-c", code, json.dumps(shots), out, str(cell), str(cols)], check=True)
print("sheet", out)
