"""Assemble concept sheets (PIL): labelled lineup, turntable strips, hero board, gait strips + GIFs.
python3 tools/mounts/sheets.py <render_dir> <out_dir>"""
import os, sys, glob
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FONTB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
NAMES = {"bramblehoof": "Bramblehoof (base pony) - withers 1.40 m",
         "cloudfleece": "Cloudfleece Ram - withers 1.22 m",
         "settwick": "Settwick Badger - back 0.98 m",
         "hearthox": "Hearthox & Willow Cart (co-op, 2 seats) - withers 1.62 m, 5.6 m long"}
BG = (246, 238, 224)
INK = (74, 52, 40)


def f(sz, bold=False):
    return ImageFont.truetype(FONTB if bold else FONT, sz)


def title(im, text, sub=None):
    w, h = im.size
    th = 56 if sub else 40
    out = Image.new("RGB", (w, h + th), BG)
    out.paste(im, (0, th))
    d = ImageDraw.Draw(out)
    d.text((14, 8), text, fill=INK, font=f(22, True))
    if sub:
        d.text((14, 34), sub, fill=(120, 96, 80), font=f(14))
    return out


def lineup(src, out):
    im = Image.open(src).convert("RGB")
    im = im.crop((0, 150, im.width, 450))
    d = ImageDraw.Draw(im)
    # player at x~130, mounts centred (ortho 17.5 m over 1600 px -> 91.4 px/m, centre x=6.0 at 800 px)
    px = lambda xm: int(800 + (xm - 6.0) * 91.43)
    labels = [(-1.3, "Player 1.86 m"), (1.2, "Settwick 0.98"), (3.6, "Cloudfleece 1.22"), (6.4, "Bramblehoof 1.40"), (11.2, "Hearthox + cart 1.62")]
    for xm, t in labels:
        x = px(xm)
        tw = d.textlength(t, font=f(16, True))
        d.rounded_rectangle((x - tw / 2 - 8, 268, x + tw / 2 + 8, 294), 8, fill=(255, 250, 240))
        d.text((x - tw / 2, 271), t, fill=INK, font=f(16, True))
    for k in range(1, 6):
        z = k * 0.5
        y = int(150 + 0 - 150) # placeholder
    d.text((8, 4), "rails every 0.5 m", fill=(255, 255, 255), font=f(13))
    title(im, "Mount scale lineup vs the 1.86 m player (side views, orthographic)",
          "Withers heights: badger 0.53 P, ram 0.66 P, pony 0.75 P, ox 0.87 P. Rider eye height on the pony ~2.6 m (arches need 3.2 m).").save(out)


def turntable(rdir, key, out):
    ims = [Image.open(p).convert("RGB") for p in sorted(glob.glob(os.path.join(rdir, f"{key}_turn_*.png")))]
    if not ims:
        return
    w, h = ims[0].size
    sheet = Image.new("RGB", (w * 3, h * 2), BG)
    for i, im in enumerate(ims[:6]):
        sheet.paste(im, ((i % 3) * w, (i // 3) * h))
    sheet = sheet.resize((int(sheet.width * 0.8), int(sheet.height * 0.8)), Image.LANCZOS)
    title(sheet, "Turntable: " + NAMES[key], "Concept sculpt (Blender, design only). 60-degree steps.").save(out)


def heroes(rdir, out):
    keys = ["bramblehoof", "cloudfleece", "settwick", "hearthox"]
    ims = [Image.open(os.path.join(rdir, f"{k}_hero.png")).convert("RGB").resize((720, 480), Image.LANCZOS) for k in keys]
    sheet = Image.new("RGB", (1440, 1000), BG)
    d = ImageDraw.Draw(sheet)
    for i, (k, im) in enumerate(zip(keys, ims)):
        x, y = (i % 2) * 720, (i // 2) * 500
        sheet.paste(im, (x, y + 20))
        d.text((x + 12, y + 1), NAMES[k], fill=INK, font=f(15, True))
    title(sheet, "Hearthvale mount concepts - riders in place", "Player rider = v2 slim body 1.86 m (cart: sturdy-masc driver + slim passenger).").save(out)


def gait(rdir, key, g, out_png, out_gif, fps=12):
    frames = sorted(glob.glob(os.path.join(rdir, f"{key}_{g}_*.png")))
    if not frames:
        return
    ims = [Image.open(p).convert("RGB") for p in frames]
    w, h = ims[0].size
    # strip: 6 of the 12 frames
    pick = ims[::2]
    sw, sh = w // 2, h // 2
    strip = Image.new("RGB", (sw * len(pick), sh), BG)
    for i, im in enumerate(pick):
        strip.paste(im.resize((sw, sh), Image.LANCZOS), (i * sw, 0))
    title(strip, f"Gait test: {NAMES[key].split(' - ')[0]} - {g}", "Rough procedural keys on the concept leg chains; every 2nd frame of a 12-frame cycle.").save(out_png)
    loop = [im.resize((int(w * 0.8), int(h * 0.8)), Image.LANCZOS).quantize(colors=128, method=Image.Quantize.MEDIANCUT) for im in ims]
    loop[0].save(out_gif, save_all=True, append_images=loop[1:], duration=int(1000 / fps), loop=0)


if __name__ == "__main__":
    rd, od = sys.argv[1], sys.argv[2]
    os.makedirs(od, exist_ok=True)
    what = sys.argv[3] if len(sys.argv) > 3 else "all"
    if what in ("all", "static"):
        if os.path.exists(os.path.join(rd, "lineup.png")):
            lineup(os.path.join(rd, "lineup.png"), os.path.join(od, "mount_concept_scale_lineup.png"))
        for k in NAMES:
            turntable(os.path.join(rd, "turn"), k, os.path.join(od, f"mount_concept_turn_{k}.png"))
        heroes(rd, os.path.join(od, "mount_concept_riders.png"))
    if what in ("all", "gait"):
        for k, g in (("bramblehoof", "walk"), ("bramblehoof", "trot"), ("cloudfleece", "bound"), ("settwick", "waddle")):
            gait(os.path.join(rd, "gait"), k, g, os.path.join(od, f"mount_concept_gait_{k}_{g}.png"), os.path.join(od, f"mount_concept_gait_{k}_{g}.gif"))
