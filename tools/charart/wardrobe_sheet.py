"""wardrobe_sheet.py out.png cols in1.png ... : labelled contact sheet (system python + PIL)."""
import sys
import os
from PIL import Image, ImageDraw
out, cols, ins = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
ims = [Image.open(p).convert("RGB") for p in ins]
w, h = ims[0].size
rows = (len(ims) + cols - 1) // cols
s = Image.new("RGB", (w * cols, h * rows), (240, 232, 220))
d = ImageDraw.Draw(s)
for i, im in enumerate(ims):
    x, y = (i % cols) * w, (i // cols) * h
    s.paste(im, (x, y))
    d.text((x + 6, y + 4), os.path.basename(ins[i]).replace(".png", "").replace("chk_", ""), fill=(60, 40, 30))
s.save(out)
print("sheet", out)
