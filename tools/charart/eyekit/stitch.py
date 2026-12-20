"""stitch.py out.png a.png b.png ... [--label "text"]  (system python3 + PIL; side-by-side sheet)"""
import sys
from PIL import Image, ImageDraw
args = sys.argv[1:]
label = None
if "--label" in args:
    i = args.index("--label"); label = args[i + 1]; del args[i:i + 2]
out, ins = args[0], args[1:]
ims = [Image.open(p).convert("RGB") for p in ins]
w = sum(i.width for i in ims); h = max(i.height for i in ims)
sheet = Image.new("RGB", (w, h + (28 if label else 0)), (240, 230, 214))
x = 0
for i in ims:
    sheet.paste(i, (x, 0)); x += i.width
if label:
    ImageDraw.Draw(sheet).text((10, h + 8), label, fill=(70, 55, 60))
sheet.save(out)
