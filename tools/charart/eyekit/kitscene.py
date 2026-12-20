"""Eye & Face kit: review scene helpers (load Character art's current v2 head, light it, render a turnaround).

Lighting follows STYLE_GUIDE §0/§7 and the AD's face-round brief: soft warm key, lavender fill, warm rim, lifted shadows.
"""
import os
import math
import numpy as np
import bpy
from mathutils import Vector

ROOT = "/home/claude/hearthvale"
CACHE = ROOT + "/tools/charart/cache"


def srgb(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def load_head(build="soft", keep_kit=False, cut_z=None):
    """Open Character art's cached v2 body, keep only the skin mesh (head + shoulders) and the rig.
    Returns (rig, body). Their old eyes/liner/brows are removed so the kit is judged alone."""
    bpy.ops.wm.open_mainfile(filepath=f"{CACHE}/v2_body_{build}.blend")
    arm = bpy.data.objects["Rig"]
    body = bpy.data.objects["Body"]
    if not keep_kit:
        for n in ("Brows", "Liner", "EyeLeft", "EyeRight", "Lashes"):
            o = bpy.data.objects.get(n)
            if o:
                bpy.data.objects.remove(o, do_unlink=True)
    if cut_z is not None:
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(body.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < cut_z], context="VERTS")
        bm.to_mesh(body.data)
        bm.free()
    return arm, body


def bone_head(arm, n):
    return np.array(arm.data.bones[n].head_local)


def setup_render(res=(640, 800), samples=48):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.02
    sc.cycles.use_denoising = os.environ.get("DENOISE", "1") == "1"
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    sc.cycles.max_bounces = 4
    sc.cycles.transparent_max_bounces = 12
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in sc.view_settings.bl_rna.properties["view_transform"].enum_items] else "Filmic"
    try:
        sc.view_settings.look = "AgX - Medium High Contrast" if sc.view_settings.view_transform == "AgX" else "Medium High Contrast"
    except Exception:
        pass
    sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "-0.3"))
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    # soft vertical gradient: lavender below, warm cream above (pleasant neutral backdrop, lifts shadows violet)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = (*srgb("#8E86C4"), 1)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (*srgb("#F3E2C8"), 1)
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -1
    mr.inputs["From Max"].default_value = 1
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs[2], mr.inputs["Value"])
    nt.links.new(mr.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], bg.inputs[0])
    bg.inputs[1].default_value = float(os.environ.get("WORLD", "0.3"))


def add_light(name, kind, loc, target, energy, col, size):
    l = bpy.data.lights.new(name, kind)
    l.energy = energy
    l.color = col
    if kind == "AREA":
        l.shape = "DISK"
        l.size = size
    o = bpy.data.objects.new(name, l)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)
    return o


def lights(center):
    """Soft warm key (camera-left, above), lavender fill (camera-right), warm rim from behind-right, soft top bounce."""
    c = Vector(center)
    out = []
    out.append(add_light("key", "AREA", c + Vector((-0.6, -1.28, 0.75)), c, 120, srgb("#FFE2B8"), 1.1))
    out.append(add_light("fill", "AREA", c + Vector((1.2, -0.9, 0.05)), c, 45, srgb("#AFA6E6"), 1.6))
    out.append(add_light("rim", "AREA", c + Vector((0.9, 0.9, 0.35)), c, 140, srgb("#FFD9A8"), 0.6))
    out.append(add_light("rim2", "AREA", c + Vector((-0.9, 0.8, 0.25)), c, 60, srgb("#C9C0FF"), 0.6))
    return out


def camera_at(center, yaw_deg, dist=0.62, lens=85, height=0.0):
    sc = bpy.context.scene
    cam = sc.camera
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam)
        sc.camera = cam
    a = math.radians(yaw_deg)
    c = Vector(center)
    loc = c + Vector((math.sin(a) * dist, -math.cos(a) * dist, height))
    cam.location = loc
    cam.rotation_euler = (c - loc).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    cam.data.clip_start = 0.01
    return cam


def render_views(center, out_png, views=((0, "front"), (35, "34"), (90, "profile")), res=(640, 800), samples=48,
                 dist=0.62, lens=85):
    """Render each view to a temp PNG and stitch them side by side into out_png."""
    setup_render(res, samples)
    lights(center)
    tiles = []
    for yaw, tag in views:
        c = list(center)
        dd = dist
        if abs(yaw) >= 80:            # profile: centre on the face/skull, a little wider
            c[1] = c[1] - 0.02
            dd = dist * 1.12
        camera_at(c, yaw, dd, lens)
        p = f"/tmp/eyekit_{tag}.png"
        bpy.context.scene.render.filepath = p
        bpy.ops.render.render(write_still=True)
        tiles.append(p)
    stitch(tiles, out_png)
    return out_png


def stitch(paths, out, label=None):
    import subprocess
    os.makedirs(os.path.dirname(out), exist_ok=True)
    cmd = ["/usr/local/bin/python3", os.path.join(os.path.dirname(os.path.abspath(__file__)), "stitch.py"), out] + list(paths)
    if label:
        cmd += ["--label", label]
    subprocess.run(cmd, check=True)
