"""Painted birch bark for `assets/textures/bark_birch/` (replaces the near-white set; Lookdev v0.2.1, AD 66/68).
Cream -> soft grey base with a faint warm drift, bold dark horizontal lenticel dashes (readable at gameplay distance), a few
black knot "eyes" with a chevron brow, and peeling patches (lighter, warm pinkish underbark, thin dark curled edge).
Image rows = V up the trunk, columns = U around it (tube(uv=True): 1 UV unit = 2 m, tile_m 1.0 -> one tile per 2 m of bark).
Everything wraps (periodic). Run: python3 tools/envart/gen_birch_bark.py"""
import os, sys, json
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "materials"))
from texlib import fbm, normalize, smoothstep, blur, blur_aniso, warp, save_set

N = 1024
PX_M = N / 2.0                      # pixels per metre of bark
rng = np.random.default_rng(2312)
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures", "bark_birch")


def stamp(canvas, cy, cx, ry, rx, prof="ellipse", val=1.0, rot=0.0):
    """Add a soft shape to a periodic canvas (wraps at the borders)."""
    n = canvas.shape[0]
    r = int(max(ry, rx) * 1.6) + 3
    ys = np.arange(-r, r + 1)
    yy, xx = np.meshgrid(ys, ys, indexing="ij")
    c, s = np.cos(rot), np.sin(rot)
    u = (xx * c + yy * s) / max(rx, 0.5)
    v = (-xx * s + yy * c) / max(ry, 0.5)
    if prof == "ellipse":
        d = u * u + v * v
        m = 1.0 - smoothstep(0.55, 1.0, d)
    elif prof == "dash":                      # lens-shaped dash: pointed ends, fat middle
        d = v * v / np.maximum(1e-3, (1 - np.clip(np.abs(u), 0, 1) ** 1.6)) ** 2 + 0.0 * u
        m = (1.0 - smoothstep(0.5, 1.0, d)) * (np.abs(u) < 1)
    else:
        m = np.zeros_like(u)
    iy = (cy + yy) % n
    ix = (cx + xx) % n
    np.maximum.at(canvas, (iy, ix), m.astype(np.float32) * val)


def main():
    # ---- base: cream to grey, faint vertical warmth drift, fine horizontal fibre
    big = fbm(N, 3, rng, octaves=3)
    mid = fbm(N, 10, rng, octaves=4)
    fibre = fbm(N, 24, rng, octaves=3, aniso=(6, 0.5))           # thin horizontal streaks
    cream = np.array([0.79, 0.765, 0.69])
    grey = np.array([0.63, 0.63, 0.62])
    warm = np.array([0.90, 0.82, 0.70])
    g = smoothstep(0.25, 0.85, big)[..., None]
    col = cream * (1 - g) + grey * g
    col = col * (1 - 0.25 * smoothstep(0.55, 0.9, mid)[..., None]) + warm * 0.25 * smoothstep(0.55, 0.9, mid)[..., None]
    col *= (0.94 + 0.08 * fibre)[..., None]
    height = 0.35 + 0.1 * fibre + 0.08 * mid

    # ---- peeling patches: lighter warm underbark, thin dark curled upper edge, slight lift in height
    peel = np.zeros((N, N), np.float32)
    edge = np.zeros((N, N), np.float32)
    for _ in range(9):
        cy, cx = rng.integers(0, N, 2)
        rx = rng.uniform(0.12, 0.26) * PX_M
        ry = rng.uniform(0.025, 0.05) * PX_M
        stamp(peel, cy, cx, ry, rx, "ellipse")
        stamp(edge, cy - int(ry * 0.75), cx, ry * 0.28, rx * 0.85, "ellipse")
    wob = (fbm(N, 16, rng) - 0.5) * 18
    peel = warp(peel, wob, wob * 0.4)
    edge = np.clip(warp(edge, wob, wob * 0.4) - peel * 0.6, 0, 1)
    under = np.array([0.86, 0.77, 0.68])
    col = col * (1 - 0.75 * peel[..., None]) + under * 0.75 * peel[..., None]
    col *= (1 - 0.55 * edge)[..., None]
    height += 0.12 * peel + 0.15 * edge

    # ---- lenticel dashes: horizontal, dark brown-black, clustered in loose bands, sizes 5-18 cm x 0.8-2 cm
    dash = np.zeros((N, N), np.float32)
    band = fbm(N, 2, rng, octaves=2, aniso=(3.5, 1))                         # density varies up the trunk (bands)
    tries = 0
    placed = 0
    while placed < 230 and tries < 8000:
        tries += 1
        cy, cx = rng.integers(0, N, 2)
        if rng.random() > smoothstep(0.35, 0.8, band[cy, cx]) ** 1.3:
            continue
        L = rng.uniform(0.025, 0.09) * PX_M * (1.6 if rng.random() < 0.12 else 1.0)
        H = rng.uniform(0.004, 0.009) * PX_M * (1.3 if L > 0.07 * PX_M else 1.0)
        stamp(dash, cy, cx, H, L, "dash", val=rng.uniform(0.75, 1.0), rot=rng.uniform(-0.06, 0.06))
        placed += 1
    # a few long, thick dark bands (the bold birch stripes you read from 10 m)
    for _ in range(5):
        cy, cx = rng.integers(0, N, 2)
        stamp(dash, cy, cx, rng.uniform(0.012, 0.02) * PX_M, rng.uniform(0.16, 0.3) * PX_M, "dash", val=0.95)
    dash = blur(dash, 0.6)
    ink = np.array([0.16, 0.12, 0.11])
    col = col * (1 - dash[..., None] * 0.92) + ink * dash[..., None] * 0.92
    height -= 0.22 * dash

    # ---- knot "eyes": black almond with a chevron brow above (where a branch fell off)
    knot = np.zeros((N, N), np.float32)
    for _ in range(4):
        cy, cx = rng.integers(0, N, 2)
        w = rng.uniform(0.05, 0.08) * PX_M
        stamp(knot, cy, cx, w * 0.35, w, "dash", val=1.0)
        for sgn in (-1, 1):
            stamp(knot, cy - int(w * 0.75), cx + int(sgn * w * 0.95), w * 0.16, w * 1.05, "dash", val=0.9, rot=sgn * 0.45)
    knot = blur(knot, 0.8)
    col = col * (1 - knot[..., None] * 0.95) + np.array([0.12, 0.10, 0.09]) * knot[..., None] * 0.95
    height -= 0.3 * knot

    # soft grime near dark marks (bark darkens around lenticels), keep it painterly
    grime = blur(np.clip(dash + knot, 0, 1), 6)
    col *= (1 - 0.18 * grime)[..., None]
    col = np.clip(col, 0, 1)
    rough = np.clip(0.78 + 0.12 * dash - 0.08 * peel + 0.05 * (fibre - 0.5), 0, 1)
    save_set(OUT, "bark_birch", col.astype(np.float32), height.astype(np.float32), normal_strength=3.0, rough=rough)
    jp = os.path.join(OUT, "bark_birch.json")
    j = json.load(open(jp))
    j["tint_ready"] = False
    j["notes"] = "U around the trunk, V up the trunk; painted cream/grey with bold lenticel dashes, knots, peeling patches (lookdev v0.2.1)"
    j["source"] = "procedural (tools/envart/gen_birch_bark.py), Hearthvale original"
    json.dump(j, open(jp, "w"), indent=1)
    print("[birch] lenticels", placed)


if __name__ == "__main__":
    main()
