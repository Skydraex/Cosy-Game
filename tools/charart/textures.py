"""Procedural, tileable character detail textures (numpy -> PNG via Blender's image API).

Each fabric: <name>_albedo.png (greyscale multiplier, ~0.75-1.0, tinted by the role colour) and <name>_normal.png
(OpenGL-style tangent normal from a height map). Applied triplanar in object space by charart_v2.gdshader.
Run: python tools/charart/textures.py  -> assets/custom/characters/v2/textures/
"""
import os
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import cc

N = 512
OUT = cc.OUT + "/v2/textures"
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / N   # 0..1, tileable when using integer frequencies


def fbm(seed, octaves=5, base=4):
    rng = np.random.RandomState(seed)
    out = np.zeros((N, N), np.float32)
    amp = 1.0
    for o in range(octaves):
        f = base * 2 ** o
        g = rng.rand(f, f).astype(np.float32)
        # bilinear upsample with wrap (tileable)
        u = xx * f
        v = yy * f
        i0 = np.floor(u).astype(int) % f
        j0 = np.floor(v).astype(int) % f
        i1 = (i0 + 1) % f
        j1 = (j0 + 1) % f
        fu = u - np.floor(u)
        fv = v - np.floor(v)
        fu = fu * fu * (3 - 2 * fu)
        fv = fv * fv * (3 - 2 * fv)
        a = g[j0, i0] * (1 - fu) + g[j0, i1] * fu
        b = g[j1, i0] * (1 - fu) + g[j1, i1] * fu
        out += (a * (1 - fv) + b * fv) * amp
        amp *= 0.5
    return out / out.max()


def knit():
    cols, rows = 16, 22   # stitches per tile
    u = xx * cols
    v = yy * rows
    fu = u - np.floor(u)
    fv = v - np.floor(v)
    # V-shaped stitch: two slanted lobes per column
    x = fu - 0.5
    lobe = np.abs(x) * 2
    y = (fv + lobe * 0.45) % 1.0
    h = np.sin(np.pi * np.clip(lobe, 0, 1)) * np.sin(np.pi * y) ** 0.7
    h *= 1 - 0.65 * np.exp(-(x / 0.06) ** 2)   # groove between the two legs of the V
    h += 0.15 * fbm(3, 3, 8)
    alb = 0.78 + 0.22 * h
    return h, alb


def linen():
    f = 96
    a = np.sin(xx * f * np.pi * 2) * 0.5 + 0.5
    b = np.sin(yy * f * np.pi * 2) * 0.5 + 0.5
    checker = (np.sin(xx * f * np.pi) * np.sin(yy * f * np.pi)) > 0
    h = np.where(checker, a, b) * 0.6 + 0.4 * fbm(5, 4, 16)
    slub = fbm(9, 3, 8)
    alb = 0.86 + 0.1 * h + 0.06 * (slub - 0.5)
    return h, alb


def denim():
    f = 110
    t = (xx + yy) * f
    h = np.abs(np.sin(t * np.pi)) ** 0.6 + 0.35 * np.sin(yy * f * 2 * np.pi) * 0.3
    n = fbm(11, 5, 4)
    h = h * 0.7 + 0.3 * fbm(12, 3, 32)
    alb = 0.72 + 0.2 * h + 0.18 * (n - 0.5)
    return h, alb


def felt():
    h = fbm(21, 6, 16)
    alb = 0.88 + 0.12 * (fbm(22, 4, 8) - 0.5)
    return h, alb


def leather():
    rng = np.random.RandomState(31)
    pts = rng.rand(260, 2).astype(np.float32)
    d = np.full((N, N), 9.0, np.float32)
    for p in pts:
        dx = np.abs(xx - p[0])
        dx = np.minimum(dx, 1 - dx)
        dy = np.abs(yy - p[1])
        dy = np.minimum(dy, 1 - dy)
        d = np.minimum(d, np.sqrt(dx * dx + dy * dy))
    h = np.clip(d * 18, 0, 1) ** 0.6
    h = 1 - h * 0.5 + 0.2 * fbm(33, 4, 8)
    alb = 0.8 + 0.12 * h + 0.12 * (fbm(34, 3, 4) - 0.5)
    return h, alb


def skin():
    h = 0.5 * fbm(41, 6, 32) + 0.5 * fbm(42, 3, 8)
    alb = 0.95 + 0.05 * (fbm(43, 4, 6) - 0.5) * 2   # subtle mottling
    return h * 0.35, alb


def hair():
    # strand-group grooves running along V (vertical in triplanar side views)
    u = xx * 40
    g = np.abs(np.sin(u * np.pi + 2.5 * fbm(51, 3, 4) * np.pi))
    fine = np.abs(np.sin(xx * 220 * np.pi + fbm(52, 2, 8) * 6))
    h = 0.7 * g ** 0.5 + 0.3 * fine
    alb = 0.78 + 0.22 * h
    return h, alb


def to_normal(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def save(path, rgb):
    img = bpy.data.images.new(os.path.basename(path), N, N, alpha=False)
    rgba = np.concatenate([rgb, np.ones((N, N, 1), np.float32)], -1)
    img.pixels = rgba[::-1].reshape(-1)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()


FABRICS = {"knit": (knit, 10.0), "linen": (linen, 6.0), "denim": (denim, 7.0), "felt": (felt, 5.0),
           "leather": (leather, 6.0), "skin": (skin, 3.0), "hair": (hair, 8.0)}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, (fn, strength) in FABRICS.items():
        h, alb = fn()
        h = (h - h.min()) / (h.max() - h.min() + 1e-6)
        save(f"{OUT}/{name}_normal.png", to_normal(h, strength).astype(np.float32))
        a = np.clip(alb, 0, 1).astype(np.float32)
        save(f"{OUT}/{name}_albedo.png", np.repeat(a[..., None], 3, -1))
        print("texture", name)
    cc.finish()
