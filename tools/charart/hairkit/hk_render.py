"""Turnaround renders of hair-kit styles on the v2 head (soft warm key, lavender fill, warm rim).
python tools/charart/hairkit/hk_render.py <outdir> <build_style> [...]   e.g. slim_long_waves slim_long_waves_hat
env: RES=300x400 SAMPLES=48 VIEWS=front,34,side,back ORTHO=0.78 HK_TZ=1.6
Writes <outdir>/<name>_<view>.png
"""
import sys
import os
import math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
VIEWS = {"front": 0, "34": 35, "side": 90, "back": 180, "34b": -40}


def skin_mats():
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        for i, m in enumerate(o.data.materials):
            if m is None:
                continue
            n = m.name.split(".")[0]
            if n in ("skin", "lips"):
                mm = bpy.data.materials.get("pv_" + n) or bpy.data.materials.new("pv_" + n)
                mm.use_nodes = True
                b = mm.node_tree.nodes["Principled BSDF"]
                b.inputs["Base Color"].default_value = (0.90, 0.60, 0.47, 1) if n == "skin" else (0.85, 0.42, 0.40, 1)
                b.inputs["Roughness"].default_value = 0.55 if n == "skin" else 0.3
                b.inputs["Subsurface Weight"].default_value = 0.0 if os.environ.get("FAST") else 0.25
                b.inputs["Subsurface Radius"].default_value = (0.02, 0.008, 0.005)
                b.inputs["Subsurface Scale"].default_value = 0.5
                o.data.materials[i] = mm
            elif n == "brow_hair":
                hm = bpy.data.materials.get("hair")
                if hm:
                    o.data.materials[i] = hm


V2 = "/home/claude/hearthvale/assets/custom/characters/v2"


def kit_face(build):
    """Show the in-game eye/face kit head instead of the old body head (AD: never render on the old face)."""
    path = f"{V2}/kits/face/face_{build}.glb"
    if not os.path.exists(path):
        return
    for o in bpy.data.objects:
        if o.type == "MESH" and (o.name == "Body_Head" or o.name.startswith(("Brows", "Eye", "Liner"))):
            o.hide_render = True
    for p in (path, f"{V2}/kits/eyes/eyes_{build}.glb"):
        if not os.path.exists(p):
            continue
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=p)
        new = [o for o in bpy.data.objects if o not in before]
        for o in new:
            if o.type == "ARMATURE":
                for c in o.children:
                    mw = c.matrix_world.copy()
                    c.parent = None
                    c.matrix_world = mw
                bpy.data.objects.remove(o, do_unlink=True)
        for o in [o for o in bpy.data.objects if o not in before and o.type == "MESH"]:
            for m in list(o.modifiers):
                o.modifiers.remove(m)
            if o.name.startswith("Icosphere"):
                o.hide_render = True
ROLE_COL = {"top": {"primary": (0.30, 0.42, 0.26), "secondary": (0.80, 0.70, 0.52)},
            "hat": {"primary": (0.72, 0.52, 0.26), "secondary": (0.55, 0.14, 0.12)}}


def add_part(path, kind):
    """Import a v2 part GLB (top/hat) as static meshes in bind pose, simple preview materials."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.type == "ARMATURE":
            for c in o.children:
                c.parent = None
            bpy.data.objects.remove(o, do_unlink=True)
    for o in [o for o in bpy.data.objects if o not in before and o.type == "MESH"]:
        for m in list(o.modifiers):
            o.modifiers.remove(m)
        for i, mat in enumerate(o.data.materials):
            role = (mat.name.split(".")[0] if mat else "primary")
            col = ROLE_COL[kind].get(role, ROLE_COL[kind]["primary"])
            mm = bpy.data.materials.new(f"pv_{kind}_{role}")
            mm.use_nodes = True
            nt = mm.node_tree
            b = nt.nodes["Principled BSDF"]
            rgb = nt.nodes.new("ShaderNodeRGB")
            rgb.outputs[0].default_value = (*col, 1)
            if len(o.data.color_attributes):
                vc = nt.nodes.new("ShaderNodeVertexColor")
                vc.layer_name = o.data.color_attributes[0].name
                mul = nt.nodes.new("ShaderNodeMix")
                mul.data_type = "RGBA"
                mul.blend_type = "MULTIPLY"
                mul.inputs[0].default_value = 1.0
                nt.links.new(rgb.outputs[0], mul.inputs[6])
                nt.links.new(vc.outputs[0], mul.inputs[7])
                nt.links.new(mul.outputs[2], b.inputs["Base Color"])
            else:
                nt.links.new(rgb.outputs[0], b.inputs["Base Color"])
            b.inputs["Roughness"].default_value = 0.8
            b.inputs["Sheen Weight"].default_value = 0.3
            o.data.materials[i] = mm


def setup(res, samples):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = os.environ.get("DENOISE", "1") == "1"
    sc.cycles.max_bounces = 4
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "AgX"
    try:
        sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    w = bpy.data.worlds.new("hkw")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.42, 0.40, 0.55, 1)
    bg.inputs[1].default_value = 0.55
    pivot = bpy.data.objects.new("pivot", None)
    sc.collection.objects.link(pivot)
    tz = float(os.environ.get("HK_TZ", "1.6"))
    pivot.location = (0, -0.03, tz)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.parent = pivot
    cam.location = (0, -3.0, 0.08)
    cam.rotation_euler = (math.radians(88.5), 0, 0)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = float(os.environ.get("ORTHO", "0.78"))
    cam.data.sensor_fit = "VERTICAL"
    sc.camera = cam
    # backdrop card behind the head (soft lavender -> warm gradient)
    me = bpy.data.meshes.new("bd")
    me.from_pydata([(-1.5, 1.2, -1.2), (1.5, 1.2, -1.2), (1.5, 1.2, 1.5), (-1.5, 1.2, 1.5)], [], [(0, 1, 2, 3)])
    bd = bpy.data.objects.new("backdrop", me)
    sc.collection.objects.link(bd)
    bd.parent = pivot
    bm = bpy.data.materials.new("bdm")
    bm.use_nodes = True
    nt = bm.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.55, 0.50, 0.68, 1)
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = (0.86, 0.74, 0.70, 1)
    mp = nt.nodes.new("ShaderNodeMapRange")
    mp.inputs[1].default_value = -1.2
    mp.inputs[2].default_value = 1.5
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    nt.links.new(sep.outputs[2], mp.inputs[0])
    nt.links.new(mp.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], em.inputs[0])
    em.inputs[1].default_value = 0.8
    nt.links.new(em.outputs[0], out.inputs[0])
    me.materials.append(bm)
    bd.visible_shadow = False
    try:
        bd.visible_diffuse = False
        bd.visible_glossy = False
    except Exception:
        pass

    def area(name, loc, energy, col, size):
        l = bpy.data.lights.new(name, "AREA")
        l.energy = energy
        l.color = col
        l.size = size
        o = bpy.data.objects.new(name, l)
        sc.collection.objects.link(o)
        o.parent = pivot
        o.location = loc
        d = Vector((0, 0, 0.05)) - Vector(loc)
        o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        return o
    area("key", (-1.4, -1.6, 1.5), 260, (1.0, 0.86, 0.68), 1.3)
    area("fill", (1.7, -1.0, 0.2), 90, (0.70, 0.66, 0.92), 1.8)
    area("rim", (1.0, 1.6, 1.1), 320, (1.0, 0.90, 0.78), 0.8)
    area("rim2", (-1.3, 1.4, 0.6), 140, (0.80, 0.78, 1.0), 0.8)
    return pivot


def main():
    args = sys.argv[1:]
    outdir = args[0]
    os.makedirs(outdir, exist_ok=True)
    rx, ry = (int(x) for x in os.environ.get("RES", "300x400").split("x"))
    samples = int(os.environ.get("SAMPLES", "48"))
    views = os.environ.get("VIEWS", "front,34,side,back").split(",")
    for name in args[1:]:
        bpy.ops.wm.open_mainfile(filepath=f"{os.environ.get('HK_CACHE', HERE + '/cache')}/{name}.blend")
        if os.environ.get("KITFACE", "1") == "1":
            kit_face(name.split("_", 1)[0])
        for o in list(bpy.data.objects):
            if o.type == "MESH" and o.name in ("Body",) and os.environ.get("HEADONLY"):
                pass
        skin_mats()
        top = os.environ.get("TOP", "sweater")
        if top:
            add_part(f"{V2}/top/{top}.glb", "top")
        hat = dict(x.split(":") for x in os.environ.get("HATS", "").split(",") if ":" in x).get(name)
        if hat:
            add_part(f"{V2}/hat/{hat}.glb", "hat")
        pivot = setup((rx, ry), samples)
        for v in views:
            pivot.rotation_euler = (0, 0, math.radians(VIEWS[v]))
            sc = bpy.context.scene
            sc.render.filepath = f"{outdir}/{name}{('_' + hat) if hat else ''}_{v}.png"
            bpy.ops.render.render(write_still=True)
    sys.stdout.flush()
    os._exit(0)


if __name__ == "__main__":
    main()
