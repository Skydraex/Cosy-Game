"""Print Godot-space bounds (x, y-up, z) of GLBs: python tools/envart/measure.py files..."""
import sys, bpy
from mathutils import Vector
for f in sys.argv[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f)
    mn = Vector((1e9,) * 3); mx = -mn
    kids = []
    for o in bpy.data.objects:
        if o.type == "MESH":
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
            kids.append(o.name)
    # Blender (x, y, z) -> Godot (x, z, -y)
    print("%s  x[%.1f..%.1f] y[%.1f..%.1f] z[%.1f..%.1f]  %s" % (f.split("/")[-1], mn.x, mx.x, mn.z, mx.z, -mx.y, -mn.y, ",".join(kids)))
