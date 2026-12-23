#!/usr/bin/env python3
"""SPEC v24: 128 px icons for wallpapers and floors (HousingCatalogue.FINISHES), drawn like the in-game patterns
(house_finish.gdshader): a rounded sample board, wallpaper above a little wainscot strip, floors seen flat with a soft edge.
Colours / patterns are read from src/housing/housing_catalogue.gd so the icons follow the data.
  python3 tools/housing/finish_icons.py [out_dir]       (default assets/icons; then re-import)
"""
import math, os, random, re, sys
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SS = 4
S = 128 * SS


def finishes():
    src = open(os.path.join(ROOT, "src/housing/housing_catalogue.gd")).read()
    out = []
    for m in re.finditer(r'"(\w+)": \{"name": "([^"]+)", "kind": "(\w+)", "pattern": (\d), "a": Color\("(\w+)"\), "b": Color\("(\w+)"\)', src):
        out.append((m.group(1), m.group(3), int(m.group(4)), "#" + m.group(5), "#" + m.group(6)))
    return out


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def wallpaper(d, box, pat, a, b):
    x0, y0, x1, y1 = box
    d.rectangle(box, fill=a)
    u = 22 * SS
    rnd = random.Random(pat)
    if pat == 0:
        for x in range(x0, x1, u):
            d.rectangle((x + u * 0.33, y0, x + u * 0.67, y1), fill=b)
    elif pat == 1:
        for j, y in enumerate(range(y0, y1 + u, u)):
            for x in range(x0 - u, x1 + u, u):
                cx = x + (u // 2 if j % 2 else 0)
                d.ellipse((cx - u * 0.17, y - u * 0.17, cx + u * 0.17, y + u * 0.17), fill=b)
    elif pat == 2:
        lt = mix(a, b, 0.5)
        for x in range(x0, x1, u):
            d.rectangle((x, y0, x + u // 2, y1), fill=lt)
        for y in range(y0, y1, u):
            d.rectangle((x0, y, x1, y + u // 2), fill=lt)
        for x in range(x0, x1, u):
            for y in range(y0, y1, u):
                d.rectangle((x, y, x + u // 2, y + u // 2), fill=b)
    elif pat == 3:
        leaf = (115, 153, 102)
        for j, y in enumerate(range(y0, y1 + u, int(u * 1.3))):
            for x in range(x0 - u, x1 + u, int(u * 1.3)):
                cx = x + (int(u * 0.65) if j % 2 else 0)
                d.ellipse((cx + u * 0.12, y + u * 0.12, cx + u * 0.42, y + u * 0.3), fill=leaf)
                for k in range(4):
                    ang = k * math.pi / 2
                    px, py = cx + math.cos(ang) * u * 0.12, y + math.sin(ang) * u * 0.12
                    d.ellipse((px - u * 0.13, py - u * 0.13, px + u * 0.13, py + u * 0.13), fill=b)
                d.ellipse((cx - u * 0.07, y - u * 0.07, cx + u * 0.07, y + u * 0.07), fill=mix(b, (255, 240, 200), 0.5))
    elif pat == 4:
        band = mix(a, b, 0.35)
        for y in range(y0, y1, int(u * 2.4)):
            d.rectangle((x0, y + u * 0.9, x1, y + u * 1.5), fill=band)
            for x in range(x0, x1 + u, int(u * 1.5)):
                cy = y + u * 0.45
                d.ellipse((x - u * 0.28, cy - u * 0.12, x + u * 0.28, cy + u * 0.12), fill=b)
                d.polygon([(x + u * 0.22, cy), (x + u * 0.45, cy - u * 0.15), (x + u * 0.45, cy + u * 0.15)], fill=b)
    else:
        for j, y in enumerate(range(y0, y1 + u, int(u * 1.4))):
            for x in range(x0 - u, x1 + u, int(u * 1.4)):
                cx = x + (int(u * 0.7) if j % 2 else 0)
                for s in (-1, 1):
                    d.ellipse((cx + s * u * 0.04 - u * 0.2 * (s < 0), y - u * 0.22, cx + s * u * 0.04 + u * 0.2 * (s > 0), y + u * 0.02), fill=b)
                    d.ellipse((cx + s * u * 0.04 - u * 0.14 * (s < 0), y - u * 0.02, cx + s * u * 0.04 + u * 0.14 * (s > 0), y + u * 0.16), fill=mix(b, a, 0.3))


def flooring(d, box, pat, a, b):
    x0, y0, x1, y1 = box
    rnd = random.Random(10 + pat)
    d.rectangle(box, fill=a)
    u = 18 * SS
    if pat == 0:
        for r, y in enumerate(range(y0, y1, u)):
            off = rnd.randint(0, 3 * u)
            x = x0 - off
            while x < x1:
                w = rnd.randint(int(2.5 * u), 5 * u)
                d.rectangle((x, y, x + w, y + u), fill=mix(a, b, rnd.random() * 0.7), outline=mix(b, (60, 40, 25), 0.4), width=SS)
                x += w
    elif pat == 1:
        g = int(u * 1.6)
        for x in range(x0, x1, g):
            for y in range(y0, y1, g):
                d.rectangle((x + SS, y + SS, x + g - SS * 2, y + g - SS * 2), fill=mix(a, b, rnd.random() * 0.6))
        for x in range(x0, x1, g):
            d.rectangle((x - SS, y0, x + SS, y1), fill=(214, 204, 186))
        for y in range(y0, y1, g):
            d.rectangle((x0, y - SS, x1, y + SS), fill=(214, 204, 186))
    elif pat == 2:
        g = int(u * 1.8)
        for i, x in enumerate(range(x0, x1, g)):
            for j, y in enumerate(range(y0, y1, g)):
                d.rectangle((x, y, x + g, y + g), fill=a if (i + j) % 2 == 0 else b)
    elif pat == 3:
        w, h = u, u * 3
        for i, x in enumerate(range(x0 - h, x1 + h, w)):
            for y in range(y0 - h, y1 + h, h):
                yy = y + (i % 2) * w
                c = mix(a, b, rnd.random() * 0.7)
                if i % 2 == 0:
                    d.polygon([(x, yy), (x + w, yy - w), (x + w, yy + h - w), (x, yy + h)], fill=c, outline=mix(b, (50, 30, 20), 0.5))
                else:
                    d.polygon([(x, yy - w), (x + w, yy), (x + w, yy + h), (x, yy + h - w)], fill=c, outline=mix(b, (50, 30, 20), 0.5))
    else:
        d.rectangle(box, fill=(140, 134, 124))
        for _ in range(140):
            cx, cy = rnd.randint(x0, x1), rnd.randint(y0, y1)
            r = rnd.randint(int(u * 0.35), int(u * 0.7))
            d.ellipse((cx - r, cy - r * 0.8, cx + r, cy + r * 0.8), fill=mix(a, b, rnd.random()))


def icon(kind, pat, a, b):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    tile = Image.new("RGB", (S, S))
    d = ImageDraw.Draw(tile)
    m = 10 * SS
    box = (m, m, S - m, S - m)
    if kind == "wallpaper":
        wallpaper(d, box, pat, rgb(a), rgb(b))
        # a little honey wainscot + cap along the bottom so it reads as a wall
        d.rectangle((m, S - m - 26 * SS, S - m, S - m), fill=(176, 128, 82))
        for x in range(m, S - m, 9 * SS):
            d.line((x, S - m - 24 * SS, x, S - m), fill=(150, 104, 64), width=SS)
        d.rectangle((m, S - m - 29 * SS, S - m, S - m - 24 * SS), fill=(196, 150, 98))
    else:
        flooring(d, box, pat, rgb(a), rgb(b))
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box, radius=16 * SS, fill=255)
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((m + 2 * SS, m + 5 * SS, S - m + 2 * SS, S - m + 5 * SS), radius=16 * SS, fill=(60, 40, 20, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(4 * SS))
    img.alpha_composite(shadow)
    img.paste(tile, (0, 0), mask)
    ImageDraw.Draw(img).rounded_rectangle(box, radius=16 * SS, outline=(94, 63, 39, 255), width=3 * SS)
    # soft top highlight
    hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(hl).rounded_rectangle((m + 4 * SS, m + 4 * SS, S - m - 4 * SS, m + 22 * SS), radius=12 * SS, fill=(255, 255, 255, 40))
    img.alpha_composite(hl)
    return img.resize((128, 128), Image.LANCZOS)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "assets/icons")
    fs = finishes()
    for fid, kind, pat, a, b in fs:
        icon(kind, pat, a, b).save(os.path.join(out, fid + ".png"))
    print("finish icons:", len(fs))


if __name__ == "__main__":
    main()
