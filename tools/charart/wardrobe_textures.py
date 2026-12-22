"""Cloth macro textures for wardrobe.gd (soft colour variation + broad fabric relief that survive at 3 m).
python3 tools/charart/wardrobe_textures.py  ->  assets/custom/characters/v2/textures/cloth_macro_albedo.png, cloth_macro_normal.png
Tileable (FFT-filtered noise). Albedo is near-white (0.86..1.0) and multiplies the garment colour: soft faded folds and patches,
value variation within +-7 % (STYLE_GUIDE soft rule). Normal = gentle large ripples (soft drape folds), sampled on UV2 (1 tile = 0.8 m)."""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets/custom/characters/v2/textures")
N = 512
rng = np.random.default_rng(7)


def band_noise(lo, hi, aniso=(1.0, 1.0)):
    f = np.fft.fftfreq(N)[:, None] * aniso[0], np.fft.fftfreq(N)[None, :] * aniso[1]
    r = np.sqrt(f[0] ** 2 + f[1] ** 2) * N
    spec = np.fft.fft2(rng.standard_normal((N, N)))
    w = np.exp(-((np.log(np.maximum(r, 1e-6)) - np.log((lo + hi) / 2)) ** 2) / (2 * (np.log(hi / lo) / 2) ** 2))
    w[0, 0] = 0
    out = np.real(np.fft.ifft2(spec * w))
    return (out - out.mean()) / (out.std() + 1e-9)


blot = band_noise(2, 6)                       # big soft patches
fold = band_noise(3, 9, aniso=(1.0, 0.3))    # vertical drape folds: they vary across u (around the body), barely along v (height)
fine = band_noise(14, 30)
val = 0.93 + 0.035 * blot + 0.025 * fold + 0.008 * fine
val = np.clip(val, 0.86, 1.0)
warm = 0.006 * band_noise(2, 5)               # tiny warm/cool drift
rgb = np.stack([val + warm, val, val - warm], -1)
os.makedirs(OUT, exist_ok=True)
Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/cloth_macro_albedo.png")
h = 0.7 * fold + 0.3 * blot
gy, gx = np.gradient(h)
s = 0.7
nrm = np.stack([-gx * s, -gy * s, np.ones_like(h)], -1)
nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(f"{OUT}/cloth_macro_normal.png")
print("macro textures", OUT, "albedo range", round(float(val.min()), 3), round(float(val.max()), 3))

# ---------------------------------------------------------------- straw plait (sun hat): wheat colours baked in (not tinted)
S = 512
y, x = np.mgrid[0:S, 0:S] / S
n_str = 16                                   # strands per tile, each direction
u = (x + y) * n_str                          # diagonal plait
v = (x - y) * n_str
fu, fv = np.floor(u), np.floor(v)
over = ((fu + fv) % 2) == 0                  # which strand is on top
tu, tv = u - fu, v - fv
prof_u = np.sin(np.pi * tu)                  # strand cross-section
prof_v = np.sin(np.pi * tv)
hgt = np.where(over, 0.6 + 0.4 * prof_u * (0.6 + 0.4 * np.sin(np.pi * tv)), 0.6 + 0.4 * prof_v * (0.6 + 0.4 * np.sin(np.pi * tu)))
streak = band_noise(20, 60, aniso=(1.0, 1.0)) * 0.02
shade = 0.66 + 0.34 * hgt + streak
wheat = np.array([0.89, 0.76, 0.47])
pale = np.array([0.96, 0.88, 0.63])
mixv = np.clip(0.5 + 0.18 * band_noise(3, 8), 0, 1)[..., None]
col = (wheat * (1 - mixv) + pale * mixv) * shade[..., None]
Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/straw_albedo.png")
gy, gx = np.gradient(hgt)
nrm = np.stack([-gx * 9.0, -gy * 9.0, np.ones_like(hgt)], -1)
nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(f"{OUT}/straw_normal.png")
print("straw textures", OUT)
