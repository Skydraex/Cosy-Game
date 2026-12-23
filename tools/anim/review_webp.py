"""Animated WebP review clips from tests/anim_review_shots frames (Animation Polish; same format as the emote rounds).
  python3 tools/anim/review_webp.py /tmp/animshots team/review/anim/r1 [fps]"""
import sys, os, glob
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
fps = float(sys.argv[3]) if len(sys.argv) > 3 else 15.0
os.makedirs(dst, exist_ok=True)
for d in sorted(glob.glob(os.path.join(src, "*"))):
    frames = sorted(glob.glob(os.path.join(d, "f*.jpg")))
    if not frames:
        continue
    ims = [Image.open(f).convert("RGB") for f in frames]
    out = os.path.join(dst, os.path.basename(d) + ".webp")
    ims[0].save(out, save_all=True, append_images=ims[1:], duration=int(1000 / fps), loop=0, quality=72, method=4)
    print(out, len(ims), "frames", os.path.getsize(out) // 1024, "KB")
