"""Assemble qa_pieces.py tiles into sheets (plain python + Pillow). usage: python3 tools/housing/qa_sheet.py out_prefix"""
import json, sys
from PIL import Image, ImageDraw
prefix = sys.argv[1]
d = json.load(open(prefix + "_tiles.json"))
names, tiles, rep = d["names"], d["tiles"], {r[0]: r for r in d["report"]}
C = 300
cols = 6
rows = (len(names) + cols - 1) // cols
top = Image.new("RGB", (cols * C, rows * (C + 22)), (240, 236, 228))
dr = ImageDraw.Draw(top)
for i, n in enumerate(names):
    im = Image.open(tiles[n + "|top"]).convert("RGB")
    x, y = (i % cols) * C, (i // cols) * (C + 22)
    top.paste(im, (x, y))
    r = rep[n]
    dr.text((x + 6, y + C + 4), "%s  %d tris  float %d" % (n, r[1], r[4]), fill=(60, 50, 40))
top.save(prefix + "_top.png")
three = Image.new("RGB", (3 * 200 + 160, len(names) * 200), (240, 236, 228))
dr = ImageDraw.Draw(three)
for i, n in enumerate(names):
    dr.text((6, i * 200 + 90), n, fill=(60, 50, 40))
    for j, vk in enumerate(("top", "34", "below")):
        three.paste(Image.open(tiles[n + "|" + vk]).convert("RGB").resize((200, 200)), (160 + j * 200, i * 200))
three.save(prefix + "_3views.png")
print("wrote", prefix + "_top.png", prefix + "_3views.png")
