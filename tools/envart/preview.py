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
    if "first_dx" not in globals():
        first_dx = dx
    for o in roots:
        o.location.x += dx
    x += (mx.x - mn.x) + 1.0
    maxh = max(maxh, mx.z - mn.z)
# ---- textured preview: mirror Lookdev's material-name -> texture-set mapping
import json
TEX = "/home/claude/hearthvale/assets/textures/"
TABLE = [("plaster", ["plaster_clean", "plaster"], True), ("roof_slate", ["roof_slate", "roof_shingle_slate"], False),
         ("roof_moss", ["roof_mossy", "roof_shingle_wood"], False), ("roof_terracotta", ["roof_terracotta", "roof_shingle_clay"], False),
         ("roof", ["roof_shingle_clay"], True), ("thatch", ["thatch", "thatch_straw"], False), ("hay", ["thatch_straw", "thatch"], False),
         ("timber", ["wood_beam", "wood_planks"], False), ("wood_dark", ["wood_beam", "wood_planks"], False),
         ("wood_honey", ["wood_beam_honey", "wood_planks"], False), ("wood_light", ["wood_beam_honey", "wood_planks"], 0.5),
         ("log_end", ["wood_endgrain"], False), ("door_green", ["wood_planks_sage", "wood_planks_painted", "wood_planks"], 0.6),
         ("door_teal", ["wood_planks_teal", "wood_planks_painted", "wood_planks"], 0.6), ("door_red", ["wood_planks_rose", "wood_planks_painted", "wood_planks"], 0.6),
         ("door", ["wood_planks_painted", "wood_planks"], 0.15), ("plank", ["wood_planks"], False), ("wood", ["wood_planks"], 0.55),
         ("bark_birch", ["bark_birch"], False), ("bark_maple", ["bark_maple", "bark_oak"], False), ("bark_elder", ["bark_elder", "bark_oak"], False),
         ("bark_star", ["bark_starwood"], True), ("bark", ["bark_oak"], False), ("brick", ["brick"], False), ("chimney_pot", ["terracotta", "brick"], True),
         ("cobble", ["cobble", "fieldstone"], False), ("stone_path", ["flagstone", "cobble"], False), ("stone_block", ["rock", "stone_foundation", "flagstone"], True), ("rock", ["rock", "fieldstone"], True),
         ("stone", ["fieldstone", "cobble", "rock"], True), ("iron", ["metal_iron"], True), ("brass", ["metal_brass"], True),
         ("burlap", ["fabric_burlap", "fabric_canvas"], True), ("rope", ["rope"], True), ("cloth_red", ["fabric_awning_red", "fabric_canvas"], True),
         ("cloth", ["fabric_canvas"], True), ("soil", ["dirt"], True)]


def tint_ready(c):
    jp = TEX + c + "/" + c + ".json"
    return json.load(open(jp)).get("tint_ready") if os.path.exists(jp) else None


def find_set(mn):
    if os.path.exists(TEX + mn + "/" + mn + "_albedo.png") and not mn.startswith("plaster"):
        return mn, bool(tint_ready(mn))
    for key, cands, tint in TABLE:
        if key in mn:
            for c in cands:
                if os.path.exists(TEX + c + "/" + c + "_albedo.png"):
                    tr = tint_ready(c)
                    if tr is not None:
                        return c, (True if tr else (tint if isinstance(tint, float) else False))
                    return c, tint
            return None, None
    return None, None


def texture_materials():
    for m in bpy.data.materials:
        mn = m.name.split(".")[0].lower()
        if mn == "leafcard":
            sn, tint = "leaves_atlas", False
            if not os.path.exists(TEX + sn + "/" + sn + "_albedo.png"):
                continue
            tile = 1.0
        else:
            sn, tint = find_set(mn)
            if not sn:
                continue
            tile = 2.0
            jp = TEX + sn + "/" + sn + ".json"
            if os.path.exists(jp):
                t = json.load(open(jp)).get("tile_m", 2.0)
                tile = t[0] if isinstance(t, list) else t
        nt = m.node_tree
        b = [n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"][0]
        import envlib
        col = envlib._hex(envlib.MATS[mn][0]) + [1.0] if mn in envlib.MATS else list(b.inputs["Base Color"].default_value)
        uvn = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        sc = 1.0 if mn == "leafcard" else 1.0 / tile
        mp.inputs["Scale"].default_value = (sc, sc, 1)
        nt.links.new(uvn.outputs["UV"], mp.inputs["Vector"])
        def img(kind, non_color=False):
            for suf in ([kind] if kind != "rough" else ["rough", "roughness"]):
                path = TEX + sn + "/" + sn + "_" + suf + ".png"
                if os.path.exists(path):
                    t = nt.nodes.new("ShaderNodeTexImage")
                    t.image = bpy.data.images.load(path, check_existing=True)
                    if non_color:
                        t.image.colorspace_settings.name = "Non-Color"
                    nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
                    return t
            return None
        a = img("albedo")
        if a:
            mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"
            mul.inputs[0].default_value = 1.0
            if tint is False:
                c = (1, 1, 1, 1)
            elif tint is True:
                c = col
            else:
                c = [col[i] + (1 - col[i]) * tint for i in range(3)] + [1]
            mul.inputs[6].default_value = c
            nt.links.new(a.outputs["Color"], mul.inputs[7])
            # vertex colour (painted tint + AO)
            vc = nt.nodes.new("ShaderNodeVertexColor")
            mul2 = nt.nodes.new("ShaderNodeMix"); mul2.data_type = "RGBA"; mul2.blend_type = "MULTIPLY"
            mul2.inputs[0].default_value = 1.0
            nt.links.new(mul.outputs[2], mul2.inputs[6]); nt.links.new(vc.outputs["Color"], mul2.inputs[7])
            nt.links.new(mul2.outputs[2], b.inputs["Base Color"])
            if mn == "leafcard":
                nt.links.new(a.outputs["Alpha"], b.inputs["Alpha"])
                m.blend_method = "CLIP"
        n = img("normal", True)
        if n:
            nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 0.9
            nt.links.new(n.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
        r = img("rough", True)
        if r:
            nt.links.new(r.outputs["Color"], b.inputs["Roughness"])


texture_materials()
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
custom = None
if "," in cam_mode:
    v = [float(x) for x in cam_mode.split(",")]
    custom = (Vector(v[:3]), Vector(v[3:6]))
    cam_mode = "front"
d = {"front": Vector((0.2, 1.0, 0.38)), "side": Vector((1.0, 0.6, 0.4)), "top": Vector((0.3, 0.6, 1.0)),
     "back": Vector((-0.2, -1.0, 0.38))}[cam_mode].normalized()
co.location = target + d * dist
if custom:
    # custom camera in Godot coords (x, y-up, z) relative to the first model's placed origin
    gx = lambda p: Vector((p.x + first_dx, -p.z, p.y))
    co.location = gx(custom[0]); target = gx(custom[1])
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
