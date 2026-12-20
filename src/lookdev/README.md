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
