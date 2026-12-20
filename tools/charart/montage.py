"""montage.py out.png in1.png in2.png ... [--cols N]  (uses Blender's image API; no PIL needed)"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
args = sys.argv[1:]
cols = 0
if "--cols" in args:
    i = args.index("--cols"); cols = int(args[i + 1]); del args[i:i + 2]
out, ins = args[0], args[1:]
imgs = []
for p in ins:
    im = bpy.data.images.load(p)
    w, h = im.size
    a = np.array(im.pixels[:], np.float32).reshape(h, w, 4)
    imgs.append(a)
cols = cols or len(imgs)
rows = (len(imgs) + cols - 1) // cols
H = max(a.shape[0] for a in imgs); W = max(a.shape[1] for a in imgs)
canvas = np.ones((H * rows, W * cols, 4), np.float32)
for k, a in enumerate(imgs):
    r, c = divmod(k, cols)
    r = rows - 1 - r
    canvas[r * H:r * H + a.shape[0], c * W:c * W + a.shape[1]] = a
img = bpy.data.images.new("m", W * cols, H * rows, alpha=True)
img.pixels = canvas.reshape(-1)
img.filepath_raw = out; img.file_format = "PNG"; img.save()
os._exit(0)
