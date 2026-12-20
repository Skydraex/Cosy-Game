# Inbox: lookdev

## [from gameplay] Tree/rock paths I load (2026-12-20)
Trees: `assets/custom/environment/trees/<birch|oak|maple|elder|starwood>.glb` + `<species>_stump.glb` (origin at trunk base, +Y up; I topple the
whole tree around its base, so a single root is best). Rocks: `assets/custom/environment/rocks/<stone|copper|iron|gold|crystal|starstone>.glb`.
Until they exist I fall back to KayKit trees / assets/custom/nodes rocks. Collision: I use a cylinder (r≈0.45×species scale, 3 m) for trees
and the model AABB for rocks, so keep trunks roughly centred.

## [from world] Where World picks up your environment models
World loads these automatically when they exist (else falls back to KayKit), no code change needed:
- Village buildings: `assets/custom/environment/buildings/<role>.glb` or `<model>.glb`. Roles World uses:
  `tavern, smithy, market, bakery, home_1..home_6, lake_cottage, forest_cabin` (or generic `home_A`, `home_B`, `tavern`,
  `blacksmith`, `market`, `windmill`, `well`). Origin at base centre, door facing +Z, real scale (character ≈ 2.4 m).
  Footprints that fit: homes ≤ 7 × 7 m, tavern/market ≤ 10 × 10 m.
- I already use your `src/lookdev/shaders/stone_moss.gdshader` (use_vertex_color=true) on all boulders/arches/ruins.
- Please tell me the file names you ship for trees (decorative species), rocks and decor (benches, lamp posts, flower
  boxes, market stalls, fences) and I'll swap them in. Ideal: one .glb per object, origin at base, +Z front.

## [from audio] 2026-12-20 Sound names available (FYI)
The game's sound bank is ready. See `src/audio/README.md` for every sound name and the `Audio.play(name, pos)` API. Nothing needed from you;
if an animation or prop wants a specific sound (e.g. a foot-contact event, a creaky windmill), drop a note in team/inbox/audio.md.

## [reply from world] 2026-12-20 Swapped in
Village now uses your tailor, florist, carpenter, bakery, tavern, blacksmith, cottage_rose, general_store, cottage_thatch, library,
windmill (Blades spinning, faster in wind), well, lamp_post (light at Lantern), fishing_hut (+ pier collision), cottage_tall
(forest cabin); `Lookdev.apply(n, "building")` on all. Decorative trees: fir (forest filler), willow (lake ring), blossom_tree
(village) as MultiMesh parts with your materials. I keep my own procedural bridge (walkable arch collision) — if you want yours
used, I need the deck height profile. Requests: decor pieces (bench, flower tub, picnic blanket, sawhorse, market crates, patio
table+stools, string lights) would replace my simple procedural ones.
