"""Painted bark sets (AD r74/r79: the library barks were Voronoi cells that read as cobblestone with green joints on big trunks).
Long vertical plates split by narrow, wandering dark fissures (image rows = V up the trunk), a soft painted value drift, lichen
flecks, and optional moss that settles IN the fissures and on the lower part of the tile (never as cell joints).
Run: python3 tools/envart/gen_bark.py [maple elder oak]"""
import os, sys, json
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "materials"))
from texlib import fbm, normalize, smoothstep, blur, warp, save_set

N = 1024
ROOT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")
PRESETS = {
    # name: (warm, grey, dark, fissure freq, plate stretch, moss amount, seed)
    "maple": ((0.50, 0.40, 0.32), (0.56, 0.52, 0.47), (0.20, 0.15, 0.12), 18, 0.16, 0.0, 1207),
    "elder": ((0.47, 0.41, 0.33), (0.55, 0.53, 0.47), (0.30, 0.25, 0.20), 18, 0.15, 0.45, 1311),   # AD r86: soft fissures like oak/maple, no ink
    "cherry": ((0.42, 0.30, 0.25), (0.47, 0.38, 0.33), (0.30, 0.22, 0.19), 22, 0.15, 0.0, 1503),   # AD r90: blossom boughs, soft, no ink
    "oak": ((0.48, 0.36, 0.25), (0.52, 0.45, 0.37), (0.18, 0.12, 0.08), 16, 0.2, 0.12, 1409),
}


def main(name="maple"):
    warm_c, grey_c, dark_c, ffreq, stretch, moss_amt, seed = PRESETS[name]
    fk = 0.6 if name in ("elder", "cherry") else 0.85     # fissure darkness: elder's twisted trunk showed them as ink outlines
    rng = np.random.default_rng(seed)
    OUT = os.path.join(ROOT, "bark_" + name)
    # fissure field: noise stretched up the trunk (low frequency along y), domain-warped so lines wander and branch
    base = fbm(N, ffreq, rng, octaves=3, aniso=(stretch, 1.0))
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
    warm, grey, dark = np.array(warm_c), np.array(grey_c), np.array(dark_c)
    g = (0.35 + 0.3 * smoothstep(0.3, 0.8, drift))[..., None]
    col = warm * (1 - g) + grey * g
    col *= (0.88 + 0.22 * plate + 0.08 * (fine - 0.5))[..., None]
    fiss = blur(fiss, 1.2 if name == "elder" else 1.6) if name in ("elder", "cherry") else fiss
    col = col * (1 - fk * fiss[..., None]) + dark * fk * fiss[..., None]
    lichen = smoothstep(0.78, 0.9, fbm(N, 14, rng, octaves=3)) * plate
    col = col * (1 - 0.35 * lichen[..., None]) + np.array([0.66, 0.68, 0.58]) * 0.35 * lichen[..., None]
    if moss_amt > 0:
        # moss creeps out of the fissures and is heavier low on the tile (tiles repeat up the trunk, so keep it patchy)
        patch = smoothstep(0.45, 0.75, fbm(N, 4, rng, octaves=3))
        near = blur(fiss, 6.0)
        moss = np.clip(smoothstep(0.08, 0.35, near) * patch * moss_amt * 1.6, 0, 1) * (1 - 0.6 * plate)
        mc = np.array([0.36, 0.46, 0.22]) * (0.85 + 0.3 * fine)[..., None]
        col = col * (1 - moss[..., None] * 0.8) + mc * moss[..., None] * 0.8
        height += 0.06 * moss
    col = blur(np.clip(col, 0, 1), 0.7)
    rough = np.clip(0.82 + 0.1 * fiss - 0.05 * lichen, 0, 1)
    save_set(OUT, "bark_" + name, col.astype(np.float32), height.astype(np.float32), normal_strength=3.2, rough=rough)
    jp = os.path.join(OUT, "bark_%s.json" % name)
    j = json.load(open(jp))
    j["notes"] = "U around the trunk, V up the trunk; long vertical plates with wandering fissures (lookdev, AD r74)"
    j["source"] = "procedural (tools/envart/gen_bark.py %s), Hearthvale original" % name
    json.dump(j, open(jp, "w"), indent=1)


if __name__ == "__main__":
    for nm in (sys.argv[1:] or list(PRESETS)):
        main(nm)
