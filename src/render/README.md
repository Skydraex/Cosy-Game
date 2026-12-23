# Rendering & Lighting (SPEC v26)

The lighting and shading stack on top of World's `SkyCycle` (sun/moon, sky, base fog, glow). Godot 4.5.1, Forward+.

| File | What it does |
|---|---|
| `render_director.gd` | Autoload `RenderDirector`. Applies the quality preset and runs the per-frame look after SkyCycle (exposure, LUT blend, mist, volumetric density, penumbra, `hv_*` shader globals). Measures GPU frame time and runs the benchmark. |
| `render_quality.gd` | `RenderQuality`: the Low / Medium / High / Ultra table, GPU auto-detect, render-scale policy, per-effect GPU-cost estimates for the perf log. |
| `render_grades.gd` | `RenderGrades`: colour-grading LUTs (16³ strips) for dawn, day, golden, dusk, night and rain. The grade pass in `src/world/shaders/grade.gdshader` blends them. |
| `render_interiors.gd` | Per walk-in room: reflection probe, VoxelGI for the building you're in, dust motes, beam fog. Works for village buildings and the player's home (any `HouseView`). |
| `render_occluders.gd` | Box occluders inside solid Lookdev buildings, for occlusion culling. |
| `render_underwater.gd`, `shaders/underwater.gdshader` | Underwater view: absorption, caustics on the bed, the surface seen from below (Snell's window). |
| `shaders/valley_mist.gdshader` | Morning mist hugging the water and the low meadows (FogVolume, High and Ultra). |
| `tests/render_shots.gd` | Review frames with the player in frame (before = `--render-legacy`). |

## Switches
- `-- --render-legacy`, or project setting `hearthvale/render_legacy=true`: no preset and no globals, so you get the v0.2.1 look
  exactly. With the project setting, a preset the player picks by hand in Settings still switches the stack on.
- `-- --render-preset=0..3` forces a preset. In game: Settings > Video > Graphics quality (Auto picks from the GPU).
- F10 in game, or `-- --render-bench`: the per-effect GPU benchmark. It writes `perf_<stamp>_render.json` beside the perf CSV.
  Every perf CSV row now carries `gpu_ms` (viewport-measured GPU time) and `render_preset`.

## Presets

| Effect | Low | Medium | High | Ultra |
|---|---|---|---|---|
| Anti-aliasing | FXAA | SMAA | TAA at native; FSR 2 above ~1100 px tall (1440p renders at ~0.76) | TAA, always native |
| Upscale target height | 900 (FSR 1) | 1080 (FSR 1) | 1100 (FSR 2) | none |
| Sharpen (grade pass) | 0.25 | 0.2 | 0.35 (none with FSR 2, which sharpens itself) | 0.3 |
| Sun shadows (Settings row) | Low: 2048, soft very low | Medium: 4096, soft medium | Medium | High: 8192, soft high |
| Penumbra (PCSS angular size) | 0 (hard filter) | 0.4° | 0.6° | 0.8° |
| Shadow distance | 60 m | 75 m | 90 m | 110 m |
| SSAO | off | low, half res | medium, half res | high, full res |
| SSIL | off | off | low, half res | medium, full res |
| SDFGI (outdoor GI) | off | off | 4 cascades, 32 rays, half res | 6 cascades, 64 rays, full res |
| Volumetric fog (light shafts) | off | off | 96×96×64 | 128×128×96 |
| Valley mist | height fog | height fog | volumetric layer | volumetric layer |
| Engine SSR (metal, glass) | off | off | off | on, 64 steps |
| Water reflection | single soft tap | 8-step ray march | 16 steps | 24 steps |
| Caustics (spectral split) | on | on | on | on |
| Skin SSS (screen space) | off | low | medium | high |
| Cloth sheen | on | on | on | on |
| Interior reflection probes | off | on | on | on |
| Interior VoxelGI | off | off | on | on |
| Dust motes | off | on | on | on |
| Glow upscale | bilinear | bilinear | bicubic | bicubic |
| Adaptive exposure | off | on | on | on |
| Mesh LOD threshold | 2.0 | 1.5 | 1.0 | 1.0 |
| Anisotropic filtering | 2× | 4× | 8× | 16× |
| Occlusion culling | on | on | on | on |
| Colour LUTs | on | on | on | on |

GPU-cost estimates per effect are in `RenderQuality.EST_MS`, in ms at 1440p on an RTX 3060 Ti-class GPU. High totals about 7.8 ms
of post/GI/shadow work on top of the base scene. They're estimates: the box here has no GPU. The real numbers come from the owner's
perf logs (the `gpu_ms` column) and the F10 benchmark.

## Notes
- **What isn't in Godot's real-time renderer:**
  - **Path tracing, spectral rendering:** not available. Their look comes from SDFGI/VoxelGI bounce light, SSIL, reflection probes,
    the water's own screen-space reflection, and a small red/green/blue split in the caustics.
  - **Contact shadows:** Godot 4.5 has no screen-space contact-shadow pass. Contact reads come from SSAO, PCSS (a sharp penumbra
    where things touch, a soft one further away) and the tight shadow bias World already uses.
  - **Denoising:** SDFGI, VoxelGI and volumetric fog are denoised by temporal accumulation and TAA/FSR 2, not by a separate pass.
- **Auto exposure:** Godot's luminance auto-exposure isn't used. It can't be tuned without a GPU here, and it fights the
  art-directed exposure per time of day. RenderDirector adapts exposure by context instead (time of day, indoors +12 %, rain), clamped
  0.9–1.3.
- **P4 lines:** MSAA is off in every preset, so SSAO can run without the silhouette lines the owner saw with MSAA 2x. Volumetric
  fog uses temporal reprojection. It stays off on Low and Medium.
- **Interior VoxelGI (P63):** never baked at the door. Performance prewarms with `RenderDirector.interiors.prebake_all()` or
  `prebake_next()`. A building that wasn't prewarmed bakes after 4 s inside. Probes are captured once, one every 0.15 s while loading.
- **Night interiors (P71):** indoor exposure is +6 % by day and -8 % at night. At night, probe intensity (0.55 → 0.08), VoxelGI
  energy (0.9 → 0.45) and the beam fog step down, so a room with its lamps off stays dim and moody, lit by moonlight through the windows.
- **Ownership:** RenderDirector writes these Environment fields after SkyCycle each frame: `tonemap_exposure`, SSAO/SSIL/SDFGI/
  volumetric/SSR, `fog_height*`. On the sun it writes `light_angular_distance`, `directional_shadow_max_distance` and
  `light_volumetric_fog_energy`. It never writes the ambient light (Interiors owns the indoor dip).
