"""Soft lime-wash plaster for the half-timbered panels (AD r100: "flat white plaster panels with no texture").
Neutral (tint_ready: the building colour tints it): a slow brushed wash (+-7 % value), a faint warm/cool drift, fine sand
grain, and soft trowel arcs. No cracks, no exposed patches, no dark lines (STYLE_GUIDE 0.1).
Run: python3 tools/envart/gen_plaster.py"""
import os, sys, json
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "materials"))
from texlib import fbm, smoothstep, blur, warp, save_set

N = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures", "plaster_wash")


def main():
    rng = np.random.default_rng(2207)
    wash = fbm(N, 3, rng, octaves=3)                                   # big soft clouds of thicker / thinner wash
    brush = fbm(N, 9, rng, octaves=2, aniso=(1.0, 0.35))               # horizontal brush drag
    wx = (fbm(N, 4, rng, octaves=2) - 0.5) * 40
    wy = (fbm(N, 4, rng, octaves=2) - 0.5) * 40
    trowel = warp(fbm(N, 14, rng, octaves=2), wx, wy)
    arcs = smoothstep(0.45, 0.55, trowel) - smoothstep(0.55, 0.65, trowel)   # faint trowel ridges
    grain = fbm(N, 120, rng, octaves=2)
    v = 0.86 + 0.07 * (wash - 0.5) * 2 + 0.035 * (brush - 0.5) * 2 + 0.02 * arcs + 0.025 * (grain - 0.5) * 2
    drift = fbm(N, 2, rng, octaves=2)
    warm = np.array([1.0, 0.985, 0.95])
    cool = np.array([0.97, 0.98, 1.0])
    col = v[..., None] * (warm * (1 - drift[..., None]) + cool * drift[..., None])
    col = blur(np.clip(col, 0, 1), 0.6)
    # same linear mean as plaster_clean, so buildings baked against that set (envlib.old_look) keep their colour
    target = np.array([0.6386, 0.6034, 0.5427])
    for _ in range(4):
        lin = np.where(col <= 0.04045, col / 12.92, ((col + 0.055) / 1.055) ** 2.4)
        col = np.clip(col * (target / lin.reshape(-1, 3).mean(0)) ** (1 / 2.2), 0, 1)
    height = 0.25 * wash + 0.15 * brush + 0.12 * arcs + 0.18 * grain
    rough = np.clip(0.86 + 0.06 * (grain - 0.5), 0, 1)
    save_set(OUT, "plaster_wash", col.astype(np.float32), height.astype(np.float32), normal_strength=1.4, rough=rough)
    json.dump({"tile_m": 2.0, "size": 1024, "group": "plaster", "tint_ready": True,
               "notes": "soft lime wash + sand grain for timber-frame panels (lookdev, AD r100)",
               "source": "procedural (tools/envart/gen_plaster.py), Hearthvale original"},
              open(os.path.join(OUT, "plaster_wash.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
