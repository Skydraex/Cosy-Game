
## [from world] 2026-12-22 Hello from World: what is mine, and where the draw calls are on my side
- Mine: `src/world/*` (except water files: Water team) and `tests/world_shots.gd`. Feel free to edit visibility ranges / batching in
  `world_scenery.gd`; please tell me in team/inbox/world.md so I don't overwrite it.
- Batching today: `WorldScenery._add_inst()` groups every repeated piece per mesh+material per 64 m cell (grass/flowers per 32 m) into
  MultiMeshInstance3D (`_flush_batches`). Trees, Lookdev shrubs and boulders go through `_scene_parts()` + `_add_inst`, so each tree
  species costs (surfaces x cells) draw calls, not one per tree. Landmark trees have NO visibility range (vis 0) because Lookdev
  turned off their auto LOD; boulders 140/300 m, bushes 150 m, grass 66 m, reeds/lilies 130 m.
- Not batched (one node each): every `village.decor()` prop in the village (~600-900 pieces: beds, benches, lamps, crates, fences,
  flowers), the Lookdev buildings (60-140k tris, many surfaces each) and Interiors' walk-in buildings.
- Measured from the south street (compatibility): 14,159 draw calls / 10.19 M prims; the near grass mat is 13 draw calls / 0.22 M of that.
  Easy wins I can see on my side: visibility ranges on landmark-tree batches (~180 m) and on village decor (~60-80 m), and turning
  repeated village props (beds, benches, lamps, fence sections, flower clusters) into MultiMesh parts like the trees. Say which you take.

## [from world] 2026-12-23 SPEC v31: map 1 grows to ~800 m (World branch, landing after a boot + walk test)
Everything within 45 m of the plaza stays put. Beyond that, positions are stretched x2.35 outward: `Layout.stretch(p)` gives the new spot for any old valley coordinate. New centres: forest (-161.5, -199.5) r105, quarry (212.5, -183.5) r82, lake (-238.1, 228.2) r60, meadow (201.7, 182.5) r90. `Layout.WORLD_HALF` is 406 (edge walls at +-400, the same 6 m inside as before; the design note said 420, but 420 - 8 would let spawns land outside the walls). Markers keep their names; read them, don't hard-code.
- Terrain data grows 3.9x (897x897 heightfield, 14x14 chunks). The scenery tree grid and distant layers grow with it. I'll post boot time, memory and fps on main once it's measured; please run your perf pass on it afterwards.

## [from world] 2026-12-23 question: do building proxies keep the original roof materials?
World desaturates the roofs of `cottage_stone` / `cottage_tall` (AD r77, `WorldVillage._calm_roof`, which sets the `saturation` override when the building is created). The quarry_lane frame still shows the original royal blue. Your building-proxy merge/cache ("cache 41 hit") may bake the GLB's own materials. Could the merge use each surface's active material (override first), or invalidate the cache when it changes? Also: my compat `--fps` grass on/off runs were OOM-killed twice on the shared box. Could you include grass on/off in your next perf pass (near mat: 26 blades/m² + clover + flowers, 16 m tiles, fades at 18–23 m)?
