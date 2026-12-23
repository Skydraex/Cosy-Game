"""`assets/textures/rock_cliff/` - painted cliff rock for the chunky-slab cliff kit and the terrain's steep slopes (AD: "big
faceted planes, not stones: each slab one soft painted gradient, a few deep soft cracks, no per-stone texture").
Neutral-warm and tint-ready: the slab vertex colour / terrain tint gives the hue. tile_m 8 (world triplanar). Periodic.
Run: python3 tools/envart/gen_rock_cliff.py"""
import os, sys, json
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "materials"))
from texlib import fbm, normalize, smoothstep, blur, warp, save_set

N = 1024
rng = np.random.default_rng(812)
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures", "rock_cliff")


def main():
    broad = fbm(N, 2, rng, octaves=3)                       # big painted value drift
    mid = fbm(N, 6, rng, octaves=3)
    grain = fbm(N, 40, rng, octaves=2)
    # a few long, deep, soft cracks: thresholded warped ridge lines at low frequency
    c1 = warp(fbm(N, 4, rng, octaves=3, aniso=(0.5, 1.0)), (fbm(N, 3, rng) - 0.5) * 80, (fbm(N, 3, rng) - 0.5) * 40)
    crack = 1.0 - smoothstep(0.0, 0.025, np.abs(c1 - 0.5))
    crack = blur(crack, 1.6) * smoothstep(0.35, 0.65, fbm(N, 3, rng))      # cracks fade in and out along their length
    shade = blur(crack, 7.0)                                                 # soft shadowed lip beside each crack
    v = 0.56 + 0.12 * (broad - 0.5) + 0.06 * (mid - 0.5) + 0.03 * (grain - 0.5)
    v = v - 0.10 * shade - 0.28 * crack
    tint = np.stack([v * 1.03, v * 1.0, v * 0.95], -1)                      # a whisper of warmth; colour comes from the tint
    height = 0.5 + 0.18 * (mid - 0.5) + 0.05 * (grain - 0.5) - 0.35 * crack - 0.08 * shade
    rough = np.clip(0.86 + 0.06 * crack - 0.04 * (broad - 0.5), 0, 1)
    save_set(OUT, "rock_cliff", np.clip(tint, 0, 1).astype(np.float32), height.astype(np.float32), normal_strength=2.2, rough=rough)
    json.dump({"tile_m": 8.0, "size": 1024, "group": "stone", "tint_ready": True,
               "notes": "painted cliff rock: broad soft planes + few deep soft cracks, no stones; use world triplanar (Lookdev material rock_cliff)",
               "source": "procedural (tools/envart/gen_rock_cliff.py), Hearthvale original"}, open(os.path.join(OUT, "rock_cliff.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
