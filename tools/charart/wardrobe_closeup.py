"""wardrobe_closeup.py <build> <garment id> <out.png>: collar (front, back) and hem close-ups of a built garment (cache/w3_*.blend)."""
import sys, os, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import cc, fit2
import render as R
build, pid, out = sys.argv[1:4]
bpy.ops.wm.open_mainfile(filepath=f"{cc.ROOT}/tools/charart/cache/w3_{build}_{pid}.blend")
arm = bpy.data.objects["Rig"]
L = fit2.landmarks(arm)
nz, hz = float(L["neck"][2]), float(L["hips"][2])
R.setup(res=(420, 320), samples=10)
tiles = []
for name, loc, tgt in (("collar_front", (0.25, -0.9, nz + 0.2), (0, 0, nz - 0.02)), ("collar_back", (-0.25, 0.9, nz + 0.25), (0, 0, nz - 0.02)),
                       ("hem_front", (0.3, -1.1, hz + 0.05), (0, 0, hz - 0.02)), ("cuff", (0.9, -0.7, float(L["wrist"][2]) + 0.25), (float(L["wrist"][0]) - 0.1, 0, float(L["wrist"][2])))):
    R.camera(loc, tgt, lens=60)
    f = f"/tmp/wr/cu_{build}_{pid}_{name}.png"
    R.render(f)
    tiles.append(f)
sys.stdout.flush()
subprocess.run(["/usr/bin/python3", os.path.join(os.path.dirname(os.path.abspath(__file__)), "wardrobe_sheet.py"), out, "4"] + tiles)
cc.finish()
