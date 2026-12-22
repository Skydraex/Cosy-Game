# World team — `src/world/`

Builds the whole valley in code: terrain, water, sky/day-night, weather hooks, village hub, plots surroundings,
secrets, scenery, foliage, ambient FX, markers and the NPC navmesh. Entry: `world_builder.gd` → node **World**
(group `world`) under `/root/Main/WorldRoot`. Deterministic from `Layout.SEED` (host and clients build the same world).

## Public API (`WorldBuilder`, `get_tree().get_first_node_in_group("world")`)
| call | notes |
|---|---|
| `height_at(x, z) -> float` | exact surface height (same triangulation as the render mesh) |
| `normal_at(x, z) -> Vector3` | terrain normal |
| `is_water(x, z) -> bool` | lake, river and ponds |
| `get_spawn_points(kind) -> Array[Vector3]` | deterministic; see kinds below |
| `is_night() -> bool`, `night_factor() -> float` | 19:30–5:30 is night; factor 0 day … 1 night (smooth) |
| `get_marker(name) -> Vector3`, `markers() -> Dictionary` | named places; list in `team/MARKERS.md` |
| `set_weather(params)`, `get_weather()` | `cloudiness, rain, storm, fog, wetness, wind, lightning` (0..1) |
| `nav` / `nav_ready` | `NavigationRegion3D` "Navigation", baked on a thread at load |
| `sky` | `SkyCycle`; `sky.force_hour(h)` pins the clock for tests (-1 = follow GameState) |
| `get_marker_yaw(name)` | facing for seats/tables |
| `apply_weather(p)`, `weather_features()` | Weather team's per-frame hook (`cloud, rain, storm, wet, fog, wind, flash`) |
| `water_kind_at(x, z)`, `water_level()` | "lake" / "river" / "pond" / "waterfall" / "" |
| `surface_at(x, z)` | footstep surface: stone / wood / dirt / sand / grass |
| `signal secret_found(id)`, `signal nav_baked`, `is_nav_ready()` | |
| `set_hearth_level(0..1)`, `set_waystone_lit(name, bool)` | main-quest hooks |

**Spawn kinds** (v2): `tree_birch, tree_oak, tree_maple, tree_elder, tree_starwood, rock_stone, rock_copper,
rock_iron, rock_gold, rock_crystal, rock_starstone, berry_bush, mushroom, flower, herb, fiber, fish_spot, bug, moonpetal`
(moonpetal: glade only; fish_spot also covers ponds + waterfall pool).
Placement: birch everywhere (groves by lake/meadow/plots), oak on the forest edge, maple deeper, elder in the
old-growth heart, starwood only in the hidden glade; quarry rocks get higher-tier the deeper (closer to the quarry
centre) they are. Legacy aliases: `tree→tree_birch, rock→rock_stone, ore_copper→rock_copper, ore_iron→rock_iron,
ore_gold→rock_gold, ore_crystal→rock_crystal`. Land points sit on the surface, never in water/village/plots/paths/
secret structures; `fish_spot`s sit on the water surface 2–8 m from shore, ≥0.6 m deep.

## Files
- `terrain_gen.gd` (`TerrainGen`) — 1 m heightfield over ±224 m: noise meadows, forest knolls, terraced quarry bowl
  open towards the village, rounded mountain rim, lake/river/pond carve (signed-distance banks + beaches), dirt path
  network (Catmull-Rom), exact-zero flats for the village (r 44 + 22 blend) and plots (+4 m margin, 12 m blend).
  Masks baked per vertex: path / forest / meadow / quarry.
- `terrain_chunks.gd` (`TerrainChunks`) — 7×7 chunks of 64 m, one HeightMapShape3D (65×65, Jolt-friendly) per chunk.
- `world_features.gd` (`WorldFeatures`) — landmarks & secrets (terrain shaping + meshes): **hidden starwood glade**
  ringed by steep hills, reached through a **hill tunnel** (rock arch, lantern); **waterfall** off the western cliffs into
  the lake with a **cave behind it** (crystal chamber); **sunken garden** east of the village (walled hollow, hidden
  stair behind a hedge, ruined columns, fountain, glowing blooms); three **lily ponds**; level pads for cottages.
- `world_water.gd` + `shaders/water.gdshader` — water surface grids with baked depth/flow (works on every renderer):
  depth tint, caustic shimmer, shoreline foam ripples, river streaks, fresnel sky tint. `shaders/waterfall.gdshader`.
- `sky_cycle.gd` (`SkyCycle`) + `shaders/sky.gdshader` — keyframed dawn/day/golden/sunset/night palette; the sun disc
  visibly arcs east→south→west (DirectionalLight follows, soft 4-split shadows), moon + stars + crescent at night,
  procedural clouds; fog with aerial perspective, glow, SSAO (Forward+ only), filmic tonemap, colour grading
  (desaturates towards blue at night); weather modulation.
- `world_village.gd` (`WorldVillage`) — the hub with Lookdev's buildings/decor (front -Z, `Lookdev.apply`), KayKit fallback:
  tailor, florist + herb garden, carpenter + yard, bakery, tavern + patio, blacksmith, general store, library (observatory),
  two spare cottages, windmill, well, the Great Hearth, benches, planters, lamp posts, village gate arch, picnic lawn,
  playground swing, fishing hut + pier, forest cabin, waystones, hollow oak, starfall ruin; produces markers + yaws.
- `world_scenery.gd` (`WorldScenery`) — (older notes) village ring (tavern, smithy, market, bakery, 6 homes, windmill with spinning
  fan, centre well, benches, flower tubs, lamp posts that light at night, flags, props), outlying lake cottage and forest
  cabin, dock, arched bridge, plots surrounds (gate lanterns, flower borders, hedges), forests (KayKit pines with sway
  shader + procedural chunky broadleaf/autumn/blossom trees), mossy rounded boulders (Lookdev `stone_moss` shader),
  two-layer distant snow-capped mountain range, water lilies + reeds, MultiMesh grass/flowers/bushes with wind,
  drifting 3D clouds. **Lookdev models are picked up automatically** from `assets/custom/environment/buildings/`.
- `world_spawns.gd` (`WorldSpawns`) — spawn points + spatial hash used to keep scenery clear of gatherables.
- `world_fx.gd` (`WorldFx`) — pollen around the camera by day, falling leaves in the forest, fireflies at night
  (meadow, lake, forest edge, plaza); glade light motes and waterfall mist live in `world_features.gd`.
- `world_meshes.gd` (`WorldMeshes`) — procedural grass tuft, flower, bush, broadleaf tree, smooth boulder.
- Night readability: moonlight + lanterns + a soft light that follows the `local_player` (or camera) at night.
- Invisible edge walls at ±196 m; tunnels/caves have ceiling colliders.

## Beauty pass v2 (refs 01–05, 16–19)
Textured splat terrain (Materials team sets: grass/forest floor/dirt path/sand/rock triplanar, cobble + flagstone plaza with a
flagstone heart and concentric bands), faceted lavender-to-warm cliffs, cumulus cloud banks with warm tops / lavender undersides,
warm `#FFE7C2` sun with blue-violet ambient, AgX tonemap, blue-lilac aerial haze, volumetric light shafts (Forward+), full-screen
grade (`shaders/grade.gdshader`: lifted cool shadows, warm highlights, vignette) on canvas layer -1, taller swaying grass, lupin and
flower clusters, stone-bordered flower beds + topiary in the plaza. Review shots: `team/review/world_v2_*.png`.

## Beauty pass v3 (producer notes 17:35)
- **Plaza** (`world_village.gd`): cobble radius `WorldVillage.PLAZA_R` = 17 m (was 19; shader, foliage keep-out and `surface_at` read it), ring
  buildings ~4 m closer. `_plaza_reserve()` registers keep-outs (stations, boards, lanes to every road) and `_free()/_take()` keep every
  piece clear of them. Fill: Lookdev fountain + benches, blossom tree with ring bench and stone tree pit, globe lamps + festoons along the
  edge, edge rhythm (raised beds / topiary / benches / urns / railings), three striped-awning market stands (library textures), station
  clutter, bunting + signpost at the south entrance, `_plaza_pockets()` flower/bush drifts on the verge.
- **Trees** (`world_scenery.gd`): `_scenery_species()` uses only Lookdev's leaf-card scenery variants (`scenery_broadleaf_a/b/c`,
  `scenery_autumn`, `scenery_fir`, plus `willow`, `blossom_tree`) out to the play boundary; KayKit pines only beyond 204 m. Never a gatherable species.
- **Lake**: `_dress_hut()` (firewood, barrels, bench, lantern, fence, rocks, reeds, lily pads); lake reeds/lilies are Lookdev pieces
  (`_decor_inst`, MultiMesh); waystones get rocks/flowers/glow mushrooms at the foot.
- **Distant range**: soft up-facing normals (no dark inner walls when the sun is behind the hills).
- **Memory**: the texture library imports VRAM-compressed with mipmaps (see `assets/textures/README.md` note). World-only tour:
  textures 764 MB -> see team/inbox/producer.md for the measured after value.
- New markers: `help_board`, `community_board`, `trading_post`, `plaza_unlock_1..5`, `hearth_ledger`, `fountain`, `tree_bench`.

## v0.2 start (owner playtest + ENV_BRIEF, 20 Dec evening)
- Plaza: `PLAZA_R` 14 m (brief target 12-13 once stations move into shops); the **fountain is the centre** (`decor/fountain_grand.glb` at
  scale 1 when imported, else `fountain` x1.45; child `Water` hidden = dry state via `set_restoration("plaza_fountain", false)`);
  Great Hearth x1.8 at `WorldVillage.HEARTH_POS`. No `Label3D` text in the world.
- `World.set_restoration(id, on)` / `is_restored(id)`, `World.nearest_land(pos)` (unstuck / out of water), markers `home_gate`,
  `home_gate_arrive` (design v12 Home Gate on the west road).
- Scenery trees x1.5-2.2 (14-20 m), firs replace every KayKit pine; lamp light pools (`WorldScenery.light_pool`).
- Owner P4 mitigations (not verified under Forward+ on this box): volumetric fog off, SSAO 0.55, cloud-band seam removed, no
  derivative normals on cliffs, distant range lit from the front. Water depth is per pixel from a baked height texture.
- Open against the brief: street plan (ring is still a ring, fronts ~26 m from the centre), terraced village terrain, LOD-ring grass
  at 10x density, height-blended terrain splats, sunk/three-band paths, rock-mesh cliffs.

## v0.2, 22 Dec (owner refs ref_23/24, ENV_BRIEF, AD rounds 36-42)
- `world_grass.gd`: near-camera grass mat (16 m tiles around the camera, 12 clumps/m2, blades shrink to nothing at 22-29 m); the
  valley-wide tufts in `WorldScenery` are the far ring. `scenery.grass.fill_now(pos)` for screenshots/teleports.
- Home Gate = Lookdev's `buildings/home_gate.glb` at scale 1 at marker `home_gate` (no code-built gate, no fallback, by producer order).
- Trees: Lookdev landmark models at scale 0.85-1.2; max 150 broadleaves within 130 m of the village, `scenery_fir` everywhere else.
  Bushes and boulders are Lookdev GLBs (`decor/bush_*`, `rocks/boulder_s|m|l`) as MultiMesh parts.
- Plaza paving 24 m (`PLAZA_R` 12) round `decor/fountain_grand.glb`; hearth at file size; retired plot land = orchard, flower meadow,
  pond garden (`pond_garden`), village green (`_build_old_plot_land`). `world_backdrop.gd` dresses the instanced home plot.
- Third far mountain plane; paths sunk 0.16 m; soft sand; lake wading shelf; low-sun shadows softened; `--no-nav` skips the navmesh bake.
- Shot tour: `tests/world_shots.gd` gameplay views `gp_*` (camera behind the real CharacterModel). On this box Forward+ needs
  `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json`, `--no-nav`, and a private copy with the texture library at 512 px (6 GB shared limit).
- NOT done: street plan (still a ring), terraced village, height-blended splats, three-band path edges, rock-kit cliffs, cumulus clouds.

## Tests
`tools/godot.sh --shot /tmp/world.png 3 --script=res://tests/world_steps.gd --views=village,lake,night` (full game), or the
low-memory World-only tour: `xvfb-run -a godot --path . --rendering-method gl_compatibility -s res://tests/world_shots.gd -- --views=...`
(views: village, plaza, plots, forest, quarry, lake, meadow, overview, sunset, night, night_meadow, dawn, river,
river_end, ground, glade, tunnel, waterfall, cave, garden, hut, plaza_n; prints a memory line at the end) → `/tmp/w_<view>.png`. `-- --world-timing` prints build
times; `--bake-nav` also bakes the navmesh in headless runs (skipped by default there).

## Performance notes
Build ≈ 1.5–2.5 s (terrain is the bulk). Terrain 49 draw calls; trees/rocks/foliage are MultiMesh batches per 64 m
cell (grass/flowers per 32 m cell with 58–70 m visibility ranges and fade), boulders 140–300 m, bushes 160 m.
≈14 lantern OmniLights (no shadows, distance-faded) + secret-place glows. Particles are small GPU systems.
Collision: one StaticBody3D per 64 m cell with simple cylinders/boxes.

## Known gaps / next
- Buildings are still KayKit until Lookdev ships `assets/custom/environment/*` (hook ready). Decorative pines are
  KayKit (graded greener); swap to Lookdev species when available.
- Navmesh doesn't exclude shallow water; NPCs should route via markers/paths.
- Terrain generation is ~2 s on load; could be cached to `user://` if needed.
