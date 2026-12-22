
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
