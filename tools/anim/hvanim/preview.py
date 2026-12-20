"""Cycles contact-sheet previews of baked clips (with the tool attached exactly as in Godot)."""
import os, math
import bpy
import numpy as np
from mathutils import Vector


def setup_scene(w=220, h=270, samples=6):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    sc.cycles.max_bounces = 2
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = False
    sc.render.image_settings.file_format = 'PNG'
    world = bpy.data.worlds.new("W") if not sc.world else sc.world
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.78, 0.86, 0.95, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    if "Sun" not in bpy.data.objects:
        sun = bpy.data.lights.new("Sun", 'SUN')
        sun.energy = 3.5
        so = bpy.data.objects.new("Sun", sun)
        so.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
        sc.collection.objects.link(so)
        # ground
        bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, 0))
        g = bpy.context.active_object
        g.name = "Ground"
        m = bpy.data.materials.new("G")
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (0.55, 0.7, 0.42, 1)
        g.data.materials.append(m)
        cam = bpy.data.cameras.new("Cam")
        cam.lens = 50
        co = bpy.data.objects.new("Cam", cam)
        sc.collection.objects.link(co)
        sc.camera = co
    return sc


VIEWS = {
    # name: (camera position, look-at)
    "front34": (Vector((-2.9, -4.4, 1.9)), Vector((0, 0, 0.95))),
    "side": (Vector((-5.2, -0.2, 1.4)), Vector((0, -0.2, 0.95))),
    "front": (Vector((0, -5.2, 1.5)), Vector((0, 0, 0.95))),
    "back34": (Vector((2.9, 4.4, 1.9)), Vector((0, 0, 0.95))),
    "left": (Vector((5.2, -0.2, 1.4)), Vector((0, -0.2, 0.95))),
}


def set_view(view, zoom=1.0, target=None):
    co = bpy.data.objects["Cam"]
    pos, look = VIEWS[view]
    if target is not None:
        look = Vector(target)
    pos = look + (pos - look) * zoom
    co.location = pos
    d = (look - pos)
    co.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()


def add_props(props):
    import math as _m
    for o in list(bpy.data.objects):
        if o.get("hv_prop"):
            bpy.data.objects.remove(o, do_unlink=True)
    for path, loc, rz in props:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        root = bpy.data.objects.new("prop", None)
        bpy.context.scene.collection.objects.link(root)
        root["hv_prop"] = True
        for o in new:
            o["hv_prop"] = True
            if o.parent is None:
                o.parent = root
        root.location = loc
        root.rotation_euler = (0, 0, _m.radians(rz))


def render_frames(engine, frames, idxs, out_png, view="front34", mark=None, zoom=0.8, target=None, extra_views=None):
    sc = setup_scene()
    tiles = []
    views = [view] + (extra_views or [])
    for v in views:
        row = []
        set_view(v, zoom, target)
        for i in idxs:
            engine.apply_baked(frames[i])
            p = "/tmp/hv_prev_%d.png" % i
            sc.render.filepath = p
            bpy.ops.render.render(write_still=True)
            img = bpy.data.images.load(p)
            a = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)
            bpy.data.images.remove(img)
            if mark is not None and i in mark:
                a[:6, :, :] = (1.0, 0.25, 0.2, 1.0)
            a[:, :2, :] = (0.15, 0.15, 0.15, 1)
            row.append(a)
        tiles.append(np.concatenate(row, axis=1))
    sheet = np.concatenate(tiles[::-1], axis=0) if len(tiles) > 1 else tiles[0]
    h, w = sheet.shape[:2]
    im = bpy.data.images.new("sheet", w, h)
    im.pixels = sheet.ravel()
    im.filepath_raw = out_png
    im.file_format = 'PNG'
    im.save()
    bpy.data.images.remove(im)
    return out_png
