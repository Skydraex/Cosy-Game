"""Preview renders / contact sheets (Cycles CPU, low samples)."""
import math
import os
import bpy
from mathutils import Vector

import cc


def setup(res=(1200, 700), samples=24, bg=(0.93, 0.89, 0.80)):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = os.environ.get("DENOISE", "0") == "1"
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    sc.cycles.max_bounces = 3
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*bg, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    # warm key, cool fill
    for name, rot, energy, col in (("key", (50, 0, -35), 2.4, (1.0, 0.93, 0.82)),
                                   ("fill", (70, 0, 140), 0.9, (0.75, 0.82, 1.0)),
                                   ("rim", (65, 0, 165), 1.6 if os.environ.get("RIM") else 0.0, (1.0, 0.88, 0.75))):
        l = bpy.data.lights.new(name, "SUN")
        l.energy = energy
        l.color = col
        l.angle = math.radians(12)
        o = bpy.data.objects.new(name, l)
        o.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(o)
    # ground
    me = bpy.data.meshes.new("ground")
    s = 30
    me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    g = bpy.data.objects.new("ground", me)
    sc.collection.objects.link(g)
    gm = bpy.data.materials.new("groundmat")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*bg, 1)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1.0
    me.materials.append(gm)


def camera(loc, target, ortho=None, lens=50):
    sc = bpy.context.scene
    cam = sc.camera
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam)
        sc.camera = cam
    cam.location = loc
    d = Vector(target) - Vector(loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    if ortho:
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = ortho
    else:
        cam.data.type = "PERSP"
        cam.data.lens = lens
    return cam


def pose(arm, action_name, frame):
    if not arm.animation_data:
        arm.animation_data_create()
    act = bpy.data.actions.get(action_name)
    if act is None:
        # glTF importer names actions e.g. "Walking_A" or "Walking_A_Rig"
        for a in bpy.data.actions:
            if a.name.startswith(action_name):
                act = a
                break
    arm.animation_data.action = act
    bpy.context.scene.frame_set(int(frame))


def action_range(name):
    for a in bpy.data.actions:
        if a.name.startswith(name):
            return a.frame_range
    return (0, 1)


def render(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
