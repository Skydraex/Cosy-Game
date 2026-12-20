"""Clothed bust review: kit on a v2 head + approved hair + a top.  python tools/charart/eyekit/bust.py out.png [build] [hair] [top]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.dirname(HERE))
import bpy
import build as B, kitscene as K, facekit as FK
V2 = FK.ROOT + "/assets/custom/characters/v2/"
out = sys.argv[1]; build = sys.argv[2] if len(sys.argv) > 2 else "slim"
hair = sys.argv[3] if len(sys.argv) > 3 else "kits/hair/long_waves.glb"
top = sys.argv[4] if len(sys.argv) > 4 else "top/blouse.glb"
arm, body, obs, L, frames = B.build_kit(build, os.environ.get("IRIS", "green"))
B.set_expr(obs, os.environ.get("EXPR", "soft_smile:0.6"))
hair_m = FK.principled("hairprev", K.srgb("#5A3220"), 0.42, vcol=True, coat=0.25, spec=0.5)
top_cols = {"primary": K.srgb("#F2E6D6"), "secondary": K.srgb("#5C6FA8"), "fixed_lace": (1, 1, 1)}
for path, kind in ((hair, "hair"), (top, "top")):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=V2 + path)
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.type != "MESH":
            continue
        o.parent = None
        for m in list(o.modifiers):
            o.modifiers.remove(m)
        ca = o.data.color_attributes
        if len(ca):
            ca[0].name = "Col"
        for i, m in enumerate(o.data.materials):
            if kind == "hair":
                o.data.materials[i] = hair_m
            else:
                nm = m.name.split(".")[0]
                o.data.materials[i] = FK.principled("top_" + nm, top_cols.get(nm, (0.8, 0.8, 0.8)), 0.85, vcol=True, spec=0.3)
    for o in [o for o in bpy.data.objects if o not in before and o.type != "MESH"]:
        bpy.data.objects.remove(o, do_unlink=True)
eyez = L["eyes"]["Left"][2]
c = (0.0, -0.06, eyez - 0.07)
vs = {"front": 0, "34": 35, "profile": 90, "34r": -35, "profile_r": -90, "side": 68, "smile": 0, "smile34": -35}
res = tuple(int(x) for x in os.environ.get("RES", "480x600").split("x"))
K.setup_render(res, int(os.environ.get("SAMPLES", "28")))
K.lights(c)
tiles = []
dist = float(os.environ.get("DIST", "1.15"))
for v in os.environ.get("VIEWS", "front,34").split(","):
    for o in obs.values():
        if o.data.shape_keys:
            for kb in o.data.shape_keys.key_blocks[1:]:
                kb.value = 0.0
    B.set_expr(obs, "smile:1" if v.startswith("smile") else os.environ.get("EXPR", "soft_smile:0.6"))
    cc_ = list(c)
    dd = dist
    if abs(vs[v]) >= 60:
        cc_[1] -= 0.02
        dd = dist * 1.1
    K.camera_at(cc_, vs[v], dd, 85)
    pth = f"/tmp/eyekit_bust_{v}.png"
    bpy.context.scene.render.filepath = pth
    bpy.ops.render.render(write_still=True)
    tiles.append(pth)
K.stitch(tiles, out, label=os.environ.get("LABEL"))
print("done"); sys.stdout.flush(); os._exit(0)
