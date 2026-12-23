"""Painted maple bark for `assets/textures/bark_maple/` (AD r74: the old set read as cobblestones on big trunks).
Long vertical plates split by narrow, wandering dark fissures (image rows = V up the trunk), warm grey-brown with a soft
painted value drift and a few lighter lichen-grey flecks. Periodic. Run: python3 tools/envart/gen_maple_bark.py"""
import os, sys, json
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "materials"))
from texlib import fbm, normalize, smoothstep, blur, warp, save_set

N = 1024
rng = np.random.default_rng(1207)
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures", "bark_maple")


def main():
    # fissure field: noise stretched up the trunk (low frequency along y), domain-warped so lines wander and branch
    base = fbm(N, 18, rng, octaves=3, aniso=(0.16, 1.0))
    wx = (fbm(N, 6, rng, octaves=3) - 0.5) * 26
    wy = (fbm(N, 5, rng, octaves=3) - 0.5) * 20
    base = warp(base, wx, wy)
    ridge = np.abs(base - 0.5) * 2.0                      # 0 on the fissure lines
    fiss = 1.0 - smoothstep(0.0, 0.1, ridge)
    base2 = warp(fbm(N, 30, rng, octaves=2, aniso=(0.12, 1.0)), wx * 0.6, wy)
    fiss = np.maximum(fiss, 0.55 * (1.0 - smoothstep(0.0, 0.08, np.abs(base2 - 0.5) * 2.0)))             # narrow dark fissures
    fine = fbm(N, 22, rng, octaves=3, aniso=(0.35, 1.0))
    plate = smoothstep(0.08, 0.6, ridge)                   # plate crowns raised, rounded
    height = 0.35 * plate + 0.08 * fine - 0.35 * fiss
    drift = fbm(N, 3, rng, octaves=2)
    warm = np.array([0.50, 0.40, 0.32])
    grey = np.array([0.56, 0.52, 0.47])
    dark = np.array([0.20, 0.15, 0.12])
    g = (0.35 + 0.3 * smoothstep(0.3, 0.8, drift))[..., None]
    col = warm * (1 - g) + grey * g
    col *= (0.88 + 0.22 * plate + 0.08 * (fine - 0.5))[..., None]
    col = col * (1 - 0.85 * fiss[..., None]) + dark * 0.85 * fiss[..., None]
    lichen = smoothstep(0.78, 0.9, fbm(N, 14, rng, octaves=3)) * plate
    col = col * (1 - 0.35 * lichen[..., None]) + np.array([0.66, 0.68, 0.58]) * 0.35 * lichen[..., None]
    col = blur(np.clip(col, 0, 1), 0.7)
    rough = np.clip(0.82 + 0.1 * fiss - 0.05 * lichen, 0, 1)
    save_set(OUT, "bark_maple", col.astype(np.float32), height.astype(np.float32), normal_strength=3.2, rough=rough)
    jp = os.path.join(OUT, "bark_maple.json")
    j = json.load(open(jp))
    j["notes"] = "U around the trunk, V up the trunk; long vertical plates with wandering fissures (lookdev, AD r74)"
    j["source"] = "procedural (tools/envart/gen_maple_bark.py), Hearthvale original"
    json.dump(j, open(jp, "w"), indent=1)


if __name__ == "__main__":
    main()
