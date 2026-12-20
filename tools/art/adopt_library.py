"""Adopt Materials-team sets (assets/textures/<set>/) as tintable detail textures for our props.
Their albedos are coloured; our props take colour from vertex colours, so we convert each albedo to a near-white
luminance detail map (keeping its painted value variation), copy the normal map and pack AO/rough/metal into ORM.
Output overrides assets/custom/textures/<surface>_{albedo,normal,orm}.png.
Run: source /home/claude/tools/bpyenv/bin/activate && python tools/art/adopt_library.py
"""
import bpy, os, json
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LIB = os.path.join(ROOT, "assets", "textures")
OUT = os.path.join(ROOT, "assets", "custom", "textures")
SIZE = 1024
ADOPT = {  # our surface -> their set
    "wood": "wood_beam", "bark": "bark_oak", "metal": "metal_iron", "cloth": "fabric_canvas", "soil": "dirt",
}


def load(path):
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(img)
    if w != SIZE:
        f = w // SIZE
        a = a.reshape(SIZE, f, SIZE, f, 4).mean(axis=(1, 3))
    return a


def save(path, a):
    h, w = a.shape[:2]
    if a.shape[2] == 3:
        a = np.dstack([a, np.ones((h, w))])
    img = bpy.data.images.new("o", w, h, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels = np.clip(a, 0, 1).astype(np.float32).ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


for surf, s in ADOPT.items():
    d = os.path.join(LIB, s)
    alb = load(os.path.join(d, f"{s}_albedo.png"))[..., :3]
    lum = alb @ np.array([0.2126, 0.7152, 0.0722])
    lum = (lum - lum.mean()) / (lum.std() + 1e-6)
    detail = np.clip(0.86 + lum * 0.1, 0.55, 1.0)
    # keep a whisper of the original hue shift (warm highs / cool lows) for the painterly feel
    hue = alb / (alb.mean(axis=2, keepdims=True) + 1e-6)
    hue = 1.0 + (hue - 1.0) * 0.15
    save(os.path.join(OUT, f"{surf}_albedo.png"), detail[..., None] * hue)
    save(os.path.join(OUT, f"{surf}_normal.png"), load(os.path.join(d, f"{s}_normal.png"))[..., :3])
    ao = load(os.path.join(d, f"{s}_ao.png"))[..., 0] if os.path.exists(os.path.join(d, f"{s}_ao.png")) else np.ones((SIZE, SIZE))
    rough = load(os.path.join(d, f"{s}_rough.png"))[..., 0]
    metal = load(os.path.join(d, f"{s}_metal.png"))[..., 0] if os.path.exists(os.path.join(d, f"{s}_metal.png")) else np.zeros((SIZE, SIZE))
    save(os.path.join(OUT, f"{surf}_orm.png"), np.dstack([ao, rough, metal]))
    meta = json.load(open(os.path.join(d, f"{s}.json")))
    print(f"  {surf} <- {s}  (their tile {meta.get('tile_m')} m)")
