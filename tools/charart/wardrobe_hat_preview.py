"""wardrobe_hat_preview.py <build> <out.png> style:hat [style:hat ...]  -> front + side renders of kit hair (_hat variant) + hat."""
import sys, os, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
import cc, fit2
import render as R
build, out, pairs = sys.argv[1], sys.argv[2], sys.argv[3:]
sub = "" if build == "slim" else build + "/"
arm, body = None, None
tiles = []
for pr in pairs:
    style, hat = pr.split(":")
    bpy.ops.wm.open_mainfile(filepath=f"{cc.ROOT}/tools/charart/cache/v2_body_{build}.blend")
    cc._MAT_CACHE.clear()
    eye = bpy.data.objects["Rig"].data.bones["LeftEye"].head_local
    for path, cols in ((f"{cc.OUT}/v2/kits/hair/{sub}{style}_hat.glb", {"": (0.42, 0.24, 0.13)}),
                       (f"{cc.OUT}/v2/hat/{sub}{hat}.glb", {"primary": (0.86, 0.60, 0.45), "secondary": (0.95, 0.90, 0.80)})):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        for o in [o for o in bpy.data.objects if o not in before and o.type == "MESH"]:
            for i, m in enumerate(o.data.materials):
                role = m.name.split(".")[0]
                mm = bpy.data.materials.new("pv")
                mm.use_nodes = True
                mm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*cols.get(role, cols.get("", (1, 1, 1))), 1)
                mm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.8
                o.data.materials[i] = mm
    R.setup(res=(360, 400), samples=8)
    for view, loc in (("front", (0.35, -1.7, eye[2] + 0.12)), ("side", (1.7, -0.25, eye[2] + 0.1)), ("back", (-0.6, 1.6, eye[2] + 0.15))):
        R.camera(loc, (0, 0.0, eye[2] + 0.03), lens=75)
        f = f"/tmp/wr/hat_{build}_{style}_{hat}_{view}.png"
        R.render(f)
        tiles.append(f)
sys.stdout.flush()
subprocess.run(["/usr/bin/python3", os.path.join(os.path.dirname(os.path.abspath(__file__)), "wardrobe_sheet.py"), out, "6"] + tiles)
cc.finish()
