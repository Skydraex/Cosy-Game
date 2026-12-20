"""Render assembled rooms (same assembly rules as src/housing/house_room.gd) with Cycles.
usage: python tools/housing/preview.py out.png [layout]
  layout: "starter" (one 3x3) | "big" (3x3 + 5x5 + 10x10) | "pieces"
"""
import bpy, sys, os, math
from mathutils import Vector
sys.path.insert(0, os.path.dirname(__file__))
from hkit import U, OUT  # noqa

out = sys.argv[1]
layout = sys.argv[2] if len(sys.argv) > 2 else "starter"
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

from hmat import STYLES, tinted_mat, lin  # noqa


def place(name, gpos, yaw_deg, style_i):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, name + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    roots = [o for o in new if o.parent is None]
    for o in new:
        if o.type == "MESH":
            for i, s in enumerate(o.material_slots):
                if s.material:
                    s.material = tinted_mat(style_i, s.material.name)
    for r in roots:
        r.location = (gpos[0], -gpos[2], gpos[1])
        r.rotation_mode = "XYZ"
        r.rotation_euler = (math.radians(90) if False else r.rotation_euler[0], 0, math.radians(yaw_deg))
    return roots


def rot(x, z, deg):
    a = math.radians(deg)
    return (x * math.cos(a) + z * math.sin(a), -x * math.sin(a) + z * math.cos(a))


SIDE_YAW = {"N": 0, "E": -90, "S": 180, "W": 90}


def room(n, cx, cz, style_i, pattern, roof_yaw=0, chim=True):
    """pattern: dict side -> list of piece kinds (len n)."""
    h = n * U / 2
    place("floor_%d" % n, (cx, 0, cz), 0, style_i)
    for side, yaw in SIDE_YAW.items():
        kinds = pattern.get(side) or (["plain_a", "window", "plain_b"] * 4)[:n]
        for i in range(n):
            lx = -h + U * (i + 0.5)
            x, z = rot(lx, -h, yaw)
            place("wall_" + kinds[i], (cx + x, 0, cz + z), yaw, style_i)
            if kinds[i] == "door":
                place("door_leaf", (cx + rot(lx - 0.64, -h + 0.15, yaw)[0], 0, cz + rot(lx - 0.64, -h + 0.15, yaw)[1]), yaw - 70, style_i)
                px, pz = rot(lx - 0.75, -h - 0.05, yaw)
                place("porch_light", (cx + px, 0, cz + pz), yaw, style_i)
        x, z = rot(-h, -h, yaw)
        place("corner", (cx + x, 0, cz + z), yaw, style_i)
    roots = place("roof_%d_%s" % (n, STYLES[style_i]["kind"]), (cx, 0, cz), roof_yaw, style_i)
    if not chim:
        for o in bpy.data.objects:
            if o.name.startswith("Chimney") and o.parent in roots:
                o.hide_render = True


if layout == "starter":
    room(3, 0, 0, 0, {"S": ["window", "door", "window"]})
    target, dist = Vector((0, 0, 2.6)), 14
elif layout == "fire":
    h = 5 * U / 2
    place("floor_5", (0, 0, 0), 0, 0)
    for i, k in enumerate(["plain_a", "window", "plain_b", "window", "plain_a"]):
        place("wall_" + k, (-h + U * (i + 0.5), 0, -h), 0, 0)
    for i, k in enumerate(["plain_b", "plain_a", "window", "plain_a", "plain_b"]):
        place("wall_" + k, (-h, 0, -h + U * (i + 0.5)), 90, 0)
    place("corner", (-h, 0, -h), 0, 0)
    place("fireplace", (0, 0, -h), 0, 0)
    target, dist = Vector((0, 3.0, 1.2)), 6.5
elif layout == "pieces":
    for i, k in enumerate(["plain_a", "plain_b", "window", "arch", "door"]):
        place("wall_" + k, (i * 1.8 - 3.6, 0, 0), 180, 0)
    target, dist = Vector((0, 0, 1.8)), 9
else:
    room(3, 0, 0, 0, {"S": ["window", "door", "window"], "E": ["plain_a", "arch", "plain_b"]})
    room(5, 3.75, 0.75, 1, {"W": ["plain_a", "plain_b", "arch", "plain_a", "plain_b"]}, roof_yaw=90, chim=False)
    room(10, 3.75 + 3.75 + 7.5, 0.75 - 1.5 * 2, 2, {})
    target, dist = Vector((7, 0, 2.6)), 34

# ground
bpy.ops.mesh.primitive_plane_add(size=120, location=(0, 0, 0))
g = bpy.context.active_object
gm = bpy.data.materials.new("ground"); gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.25, 0.45, 0.12, 1)
g.data.materials.append(gm)
# light
bpy.ops.object.light_add(type="SUN", location=(0, 0, 10))
sun = bpy.context.active_object
sun.data.energy = 3.5
sun.data.color = (1.0, 0.92, 0.8)
sun.data.angle = math.radians(8)
sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.7, 0.95, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
# camera (from the south-west, looking at the front)
cam_d = bpy.data.cameras.new("c"); cam_d.lens = 35
cam = bpy.data.objects.new("c", cam_d); sc.collection.objects.link(cam); sc.camera = cam
az, el = (math.radians(-100), math.radians(18)) if layout == "fire" else (math.radians(-125), math.radians(24))
cam.location = target + Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el))) * dist
d = target - cam.location
cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"
sc.cycles.samples = 24
sc.cycles.use_denoising = True
sc.render.resolution_x, sc.render.resolution_y = 1100, 700
sc.view_settings.view_transform = "Standard"
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("[preview] wrote", out)
