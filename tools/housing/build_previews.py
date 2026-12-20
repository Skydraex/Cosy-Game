"""Assembled room previews for the UI catalogue + blueprint icons.
usage: python tools/housing/build_previews.py
writes assets/custom/housing/room_{3,5,10}_preview.glb and assets/custom/housing/icons/blueprint_room_{N}x{N}.png
"""
import bpy, sys, os, math
from mathutils import Vector
sys.path.insert(0, os.path.dirname(__file__))
from hkit import U, OUT  # noqa

SIDE_YAW = {"N": 0, "E": -90, "S": 180, "W": 90}


def rot(x, z, deg):
    a = math.radians(deg)
    return (x * math.cos(a) + z * math.sin(a), -x * math.sin(a) + z * math.cos(a))


def place(name, gpos, yaw):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, name + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    for r in [o for o in new if o.parent is None]:
        r.location = (gpos[0], -gpos[2], gpos[1])
        r.rotation_mode = "XYZ"
        r.rotation_euler = (0, 0, math.radians(yaw))
    return new


def window_at(n, i):
    return {3: i == 1, 5: i in (1, 3)}.get(n, i in (1, 3, 6, 8))


def assemble(n, kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    h = n * U / 2
    place("floor_%d" % n, (0, 0, 0), 0)
    for side, yaw in SIDE_YAW.items():
        for i in range(n):
            lx = -h + U * (i + 0.5)
            k = "door" if (side == "S" and i == n // 2) else ("window" if window_at(n, i) else ("plain_a" if i % 2 == 0 else "plain_b"))
            x, z = rot(lx, -h, yaw)
            place("wall_" + k, (x, 0, z), yaw)
            if k == "door":
                hx, hz = rot(lx - 0.615, -h + 0.15, yaw)
                place("door_leaf", (hx, 0, hz), yaw)
        x, z = rot(-h, -h, yaw)
        place("corner", (x, 0, z), yaw)
    place("roof_%d_%s" % (n, kind), (0, 0, 0), 0)


def join_all():
    bpy.ops.object.select_all(action="DESELECT")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    ob = bpy.context.view_layer.objects.active
    ob.name = "RoomPreview"
    return ob


def icon(path, n):
    sc = bpy.context.scene
    # tint preview: teal roof via the same UV-mask trick as preview.py (simplified: vertex colour + mask)
    for m in bpy.data.materials:
        if not m.use_nodes:
            continue
        nt = m.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if bsdf is None:
            continue
        ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Color"
        uvn = nt.nodes.new("ShaderNodeUVMap")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(uvn.outputs["UV"], sep.inputs[0])
        roofm = nt.nodes.new("ShaderNodeMath"); roofm.operation = "SUBTRACT"; roofm.inputs[1].default_value = 0.5
        nt.links.new(sep.outputs["X"], roofm.inputs[0])
        cl = nt.nodes.new("ShaderNodeClamp"); nt.links.new(roofm.outputs[0], cl.inputs[0])
        m2 = nt.nodes.new("ShaderNodeMath"); m2.operation = "MULTIPLY"; m2.inputs[1].default_value = 2.0
        nt.links.new(cl.outputs[0], m2.inputs[0])
        mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"
        nt.links.new(m2.outputs[0], mix.inputs["Factor"])
        mix.inputs[6].default_value = (1, 1, 1, 1)
        mix.inputs[7].default_value = (0.08, 0.38, 0.36, 1)
        mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs["Factor"].default_value = 1
        nt.links.new(ca.outputs["Color"], mul.inputs[6]); nt.links.new(mix.outputs[2], mul.inputs[7])
        nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.8
    bpy.ops.object.light_add(type="SUN")
    sun = bpy.context.active_object
    sun.data.energy = 4.0
    sun.rotation_euler = (math.radians(45), 0, math.radians(-40))
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.8, 0.85, 1.0, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    cd = bpy.data.cameras.new("c"); cd.type = "ORTHO"
    h = n * U / 2
    cd.ortho_scale = (n * U + 1.2) * 1.55
    cam = bpy.data.objects.new("c", cd); sc.collection.objects.link(cam); sc.camera = cam
    target = Vector((0, 0, 2.6 + n * 0.12))
    az, el = math.radians(-120), math.radians(30)
    cam.location = target + Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el))) * 60
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = 256
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    os.makedirs(os.path.join(OUT, "icons"), exist_ok=True)
    for n in (3, 5, 10):
        assemble(n, "shingle")
        join_all()
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "room_%d_preview.glb" % n), export_format="GLB",
                                  export_vertex_color="ACTIVE", export_normals=True, export_yup=True)
        icon(os.path.join(OUT, "icons", "blueprint_room_%dx%d.png" % (n, n)), n)
        print("[previews] room", n)
