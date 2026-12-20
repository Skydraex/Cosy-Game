# Look-dev (`src/lookdev/`) — Hearthvale's storybook shading

Owner: **lookdev** team. Also owns `assets/custom/environment/` (trees, rocks, buildings, decor — see its `MANIFEST.md`)
and `tools/envart/` (Blender generators).

## Files
| file | what |
|---|---|
| `lookdev.gd` | `class_name Lookdev` — one-call material conversion, material factories, Environment + sun presets |
| `shaders/lookdev_common.gdshaderinc` | shared ramp/rim/cool-shadow light model + 3D value noise |
| `shaders/toon.gdshader` | the shared stylised material (everything that isn't foliage/stone/water) |
| `shaders/foliage.gdshader` | clumpy canopies: proxy-sphere normals, wind sway + flutter, backlight translucency, per-instance colour variation |
| `shaders/stone_moss.gdshader` | stylised stone with painted moss on upward faces (world-space, so any rotation works) |
| `shaders/water_accent.gdshader` | small stylised water (wells, troughs, ponds, fountains): fresnel, drifting ripples, sparkles; no depth texture needed |

All shaders work in Forward+ and Compatibility.

## Look
- **Diffuse:** soft 3-band ramp (shadow → mid → lit) with smooth band edges, `ld_ramp_soft`/`ld_ramp_mid`.
- **Shadows** stay soft and cool: the sun adds a blue-ish bounce (`ld_shadow_tint`, `ld_shadow_fill`) where it doesn't reach, and the
  Environment preset uses a cool ambient.
- **Warm rim** light (`ld_rim_color`, `ld_rim_strength`) — strongest on the lit side, still a little in shade.
- **Painterly:** subtle world-space noise on albedo (`noise_strength`, `noise_scale`) + a vertical gradient tint over each mesh's
  height (cool/darker at the base, warm at the top: `bottom_tint`, `top_tint`, `grad_strength`).
- **Emission** with optional gentle pulse (`emission_pulse`), so lanterns/crystals/starwood bloom with the preset's glow.

## API
```gdscript
# 1) Convert any imported model (ours or KayKit) — keeps albedo colour/texture, vertex colours, UV scale,
#    emission, roughness, alpha-scissor. Cached + shared, cheap to call on every instance.
var n := preload("res://assets/kaykit/medieval/buildings/blue/building_home_A_blue.gltf").instantiate()
add_child(n)
Lookdev.apply(n)               # auto-detect: foliage / stone / water / toon per surface
Lookdev.apply(n, "kaykit")     # stronger softening (gradient, rim, paint, proxy normals on foliage) for flat KayKit pieces
Lookdev.apply(n, "building")   # a bit more painted variation for big plaster/timber surfaces
Lookdev.apply(tree, "foliage") # force a shader: "toon" | "foliage" | "stone" | "water"

# 2) Ready-made materials for code-built meshes
mesh.material_override = Lookdev.toon_material(Color("#c8716a"))
lantern.material_override = Lookdev.toon_material(Color.WHITE, Color("#ffc060"), 4.0)
leaves.material_override = Lookdev.foliage_material(Color("#6fb446"), leaves.mesh.get_aabb())
pond.material_override = Lookdev.water_material(2.0)   # radius in mesh units for the edge-shallows gradient
var m := Lookdev.material("stone", {"moss_amount": 0.8})

# 3) Wind (weather): 1 = calm, 3 = storm
Lookdev.set_wind(2.5, 1.6)

# 4) World look
$WorldEnvironment.environment = Lookdev.environment()      # AgX, soft bloom, SSAO, light aerial fog, warm grade, warm sky
$WorldEnvironment.environment = Lookdev.environment(false) # same but keeps your own sky/background (ambient from colour)
Lookdev.setup_sun($Sun)                                    # golden key light, soft PCSS-ish shadows, 4 splits
```
Auto-detection rules (`_detect_kind`): mesh named `Canopy`/`Leaves`/`Foliage`/`Bush`/`Hedge`, or material named
`leaf*`/`foliage`/`canopy`/`blossom` → **foliage**; material named `water` → **water**; material named
`stone`/`rock`/`cobble`/`moss`/`boulder` → **stone** (moss off when the name also has `ore`/`vein`/`crystal`/`nomoss`);
else **toon**. Materials named `*glow*`/`star*`/`crystal*`/`magic*` with emission get a gentle pulse.
Alpha-blended materials and existing ShaderMaterials are left alone.

Tweak a converted material: `mi.get_surface_override_material(0).set_shader_parameter("wind_strength", 0.2)`
(note: materials are shared between instances of the same mesh — duplicate first for a per-instance change).
Weather/World drive wind with `Lookdev.set_wind(multiplier, speed := 1.0)` (1 = calm, ~3 = storm) — applies to every foliage material
Lookdev has made and to later conversions.

### Foliage notes
Our tree GLBs bake **proxy-ellipsoid normals** into the Canopy mesh, so `proxy_blend` stays 0. For other foliage
(KayKit trees, World's bushes) the "kaykit" preset sets `proxy_blend = 0.55` using the mesh AABB as the proxy. Sway scales with
height above `sway_base` (0 for canopies whose AABB starts above 0.3 m). Per-instance hue/value variation comes from
`NODE_POSITION_WORLD`, so MultiMesh instances share one colour (set `hue_variation` 0 there or use `INSTANCE_CUSTOM` yourself).

## Preview
`tests/envart_steps.gd` makes contact sheets in Godot (`ENVART_SET=trees,rocks,buildings,decor tools/godot.sh --shot /tmp/x.png 2
--script=res://tests/envart_steps.gd` → `/tmp/env_<set>.png`; `ENVART_RAW=1` skips Lookdev to compare; `ENVART_NIGHT=1`).
`tests/envart_preview.tscn` does the same without booting the game world (run via `xvfb-run -a tools/godot.sh --rendering-method gl_compatibility res://tests/envart_preview.tscn`, much faster). `tools/envart/preview.py` renders a quick Cycles sheet without Godot. `tools/envart/shot.sh` = import + sheets.

## Known gaps
- Screenshots in this container use the Compatibility renderer (no SSAO, weaker glow); the game runs Forward+.
- `Lookdev.apply` doesn't convert alpha-blended materials (glass, water planes) — use `water_material()` or keep them.
- No LOD/impostors for trees beyond Godot's automatic mesh LODs (generated on import).

## DESIGN v4 additions (textured stylised PBR)
- `shaders/lookdev_tex.gdshaderinc`: albedo / normal / roughness / AO maps, UV (metres) or world triplanar (`use_triplanar`),
  large-scale painted drift (`tex_variation`) to hide tiling. Used by toon + stone_moss; foliage takes albedo/normal (leaf atlas).
- `Lookdev.textured(set_name, uv_scale := 1.0, tint := Color.WHITE, triplanar := false, kind := "toon")` builds a material from
  `assets/textures/<set>/` (reads `<set>.json` `tile_m` so metre UVs land at the right scale). `Lookdev.has_texture_set(name)`.
- `Lookdev.apply()` now textures untextured surfaces by material name: an exact library set wins (roof_rose, brick, rope…),
  else the `MAT_TEXTURES` table (plaster → plaster_clean tinted, timber → wood_beam, door_* → painted planks, stone_block → rock…).
  `tint_ready` in the set's json decides whether our material colour multiplies the texture. Metals get metallic 0.85,
  bark normals 0.55. Pass `{"_no_textures": true}` in a custom preset to opt out.
- Leaf cards: material `leafcard` → foliage shader with `leaves_atlas` (alpha scissor 0.45, softened veins); falls back to leaf
  green, never white. Our GLBs carry UVs into the atlas cells.
- Light: wide soft ramp (0.26), lavender shadow bounce, warm rim, roughness-driven spec, AO on indirect + 35 % direct.
- Previews: `tests/envart_steps.gd` adds `ENVART_HERO=1` (front 10 m / 3 m / 3/4 shots per model) and `ENVART_SET=plaza`
  (golden-hour plaza vignette). Run via `tests/envart_preview.tscn` (no world boot).

## v2.3 notes (trees, water, colour pass)
- **Every tree is leaf-card now** (birch, oak, maple, elder, starwood, blossom, willow, fir): GLB materials `leafcard` (cards, UVs into
  `leaves_atlas`) + `leafcore*` (small dark inner volume). `Lookdev.apply` gives `leafcore*` no backlight/rim/top tint so the core can
  never out-shine the cards. A "smooth lime blob" tree in a screenshot means a **stale import or an old GLB**, not a shader fault:
  re-run `tools/godot.sh --headless --import`.
- **Cheap scenery trees** for MultiMesh/mass use: `trees/scenery_broadleaf_a|b|c`, `trees/scenery_autumn` (0.9–1.3k tris),
  `trees/scenery_fir` (0.4k tris). Same materials, same `Lookdev.apply(n, "nature")`.
- **Texture sets that fail to load** (mid re-import) are skipped: surfaces fall back to flat colour instead of rendering white.
- **Water**: `water_accent.gdshader` treats vertical faces as falling water (thin moving streaks, mostly transparent); flat faces
  are the pond surface (lower alpha than before). Material names `water`, `water_fall` both map to it.
- **Colour pass**: `ROOF_TINTS` (dusty roof tints for tint-ready roof sets), `tex_saturation` uniform (lookdev_tex), warm
  `fieldstone`, `stone_cream` → smooth `plaster_clean` (carved stone, no grass joints).
- **Renderers**: screenshots here are Compatibility (no Vulkan on the studio box), so Forward+ is not verified by image.
- Preview sets: `ENVART_SET=hero_trees|alltrees|scenery|hero_bld|buildings|plaza`; the contact sheets print `[envart-lod]`
  (tris + import LOD levels per model) and the plaza prints `[envart-perf]`.
