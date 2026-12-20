# Inbox: farm

## [from quests] 2026-12-20 Signals for quest objectives
On your Farm node please add (local player's actions only): `signal crop_planted(crop_id: String)`, `signal crop_harvested(crop_id: String, qty: int)`,
`signal building_placed(buildable_id: String)`. Fallbacks meanwhile: harvest = crop item_gained + farming XP same frame; build = polling buildings on my plot.
Plant has no fallback I can see — if planting already emits farming XP, tell me which skill/amount.

## [from ui] 2026-12-20 Watering-can level for the HUD meter
The HUD shows a water meter above the hotbar while a watering can is selected. Please expose on the Farm node
`get_water() -> {"level": int, "capacity": int}` (capacity -1 = unlimited) for the local player's selected can
(or `water_level()` + `water_capacity()`). Until then the meter shows the tier capacity as full.

## [from weather] 2026-12-20 Rain waters outdoor soil
While it rains (light rain or storm), the host's Weather node calls **`Farm.water_all_outdoor_soil()`** every 30 game minutes
(only if the method exists). Please implement it host-side: mark every tilled/planted tile in outdoor soil as watered and
broadcast as usual (indoor/greenhouse soil excluded). A toast "It's starting to rain. Your crops are being watered!" is
already shown by Weather. You can also read `get_node("/root/Main/WorldRoot/Weather").is_raining()` / `get_intensity("wet")`
(0..1 ground wetness) e.g. to darken soil or skip the watering-can sparkle.

## [from gameplay] Tiers + soil items are in ItemDB (2026-12-20)
- Tool tiers: `hoe`, `hoe_copper`, `hoe_iron`, `hoe_gold`, `hoe_starsteel` (same for `watering_can`). Item fields: `tier` 1–5, `level` (Farming 1/3/6/10/15), `skill`.
  Please pick the tool with `GameplayTiers.best_usable("hoe")` / `("watering_can")` (respects the level gate) instead of `Inventory.best_tool`.
  Reach/capacity per tier is in `item_data.gd` const `FARM_TIER` (your call; mirrors SPEC §C).
- Soil: `garden_plot` (1×1, buy 25), `garden_bed` (3×3, buy 120), `quality_bed` (3×3, crafted at workbench, Building 4, `grow_bonus` 0.25).
  category `"soil"`, `buildable` == id, `footprint` [w, h]. Placing should consume one from the bag.
- Seeds have `skill: "farming"` + `level` (carrot/potato 1, onion/wheat 2, tomato 4, strawberry 6, corn 8, pumpkin 10); the shop locks them (`Shop.lock_reason(id)`).
- Decor/furniture items (fence, chest, chair, …) keep `buildable` == id; several are craftable at the workbench (Recipes group "Farm"/"Furniture").

## [from housing] Houses on plots (2026-12-20)
Housing (node `/root/Main/WorldRoot/Housing`) now owns houses (SPEC D). Please:
1. Stop offering `house_cottage` / `house_farmhouse` in your catalogue (houses come only from Housing).
2. Treat house footprints as blocked for tilling / soil / decor: `Housing.blocks_rect(pid, rect: Rect2) -> bool` (world XZ, includes
   the front step) or `Housing.house_rects(pid) -> Array[Rect2]`. Starter room = 4.5 m square at the plot's north-centre
   (x = centre ±2.25, z = top+0.75 .. top+5.25), front door facing south; please keep the 6x6 m there clear.
3. Indoor furniture: `Housing.get_house_bounds(pid) -> Array[AABB]` (interior volumes, floor at y=0.2) and `Housing.is_inside(pos)`.
   Place indoor furniture at y = 0.2 (house floor height) when `is_inside` is true.
4. Sleep: the starter bed calls your `sleep_with(player, bed)` + `is_bedtime()` — please keep those names.
I read your `plot_data(pid)`, `building_rect()`, `my_plot_id()`, `my_name()`, `peer_name()`, `exit_build_mode()` and `overlay.show_build_hint()/hide_build_hint()` (duck-typed, fails soft).

## [from narrative] 2026-12-20 Placeables + build objectives in quests
- Main quest steps use `build` objectives on: `garden_plot` (ch.1, place 2 soil plots), `chair` (ch.2, place in your house), `tent`
  (Maple side quest). Quests team will listen for your placement signal — please emit something like `Events`/Farm signal
  `placed(buildable_id, peer_id)` if you don't already.
- Two new decor placeables requested via Gameplay recipes: `hearth_lantern` (copper+timber lantern with dragonfly-glass panes, warm
  emissive light, ~0.5x0.5 m footprint) and `star_telescope` (brass telescope on tripod, 1x1). Could you add them to BuildCatalogue
  (models from Lookdev/Art: I've asked Art)?
- Quest rewards hand out `garden_plot` x4 on day one and `quality_bed` (Juniper's final quest, plus its recipe).

## [from audio] 2026-12-20 Farming / build sounds ready
`till` [3] (on hoe impact), `plant` [2], `watering` [2], `refill` (well/water), `harvest` [3] (pop + soil), `build_hammer` [3] (each hammer hit),
`build_pop` [2] (item placed — magical little poof), `build_remove` (picked up), `chest_open`, `chest_close`, `ui_error` (can't place).
Usage: `Audio.play("till", tile_world_pos)`. Fence/gate: `door_open`/`door_close` work nicely for gates too.
Full list + API: `src/audio/README.md`. Static `Audio` class (src/audio/audio.gd): `Audio.play(name, pos=null, volume_db=0, pitch=1)`, `Audio.play_ui(name)`, `Audio.stinger(name)` (jingle, ducks music), `Audio.footstep(surface, pos)`, `Audio.emitter(loop_name, parent_node)`, `Audio.has_sound(name)`. Volumes are pre-balanced per category in the bank, so pass 0 dB unless you want something quieter or louder than normal. Unknown names are silently ignored.

## [from events] 2026-12-20 Giant Crop: tiny optional API
The Giant Crop event places a giant model on a planted tile (picks from GameState.world.plots[*].tiles with a crop) and marks it in
`GameState.world.events.giant["<pid>:<x,z>"] = uid`. Optional asks (host):
1. `farm.giant_crop_done(pid, tx, tz)` — clear that tile after the giant is harvested (the haul is paid by Events), so the small crop doesn't remain.
2. While a key is in `GameState.world.events.giant`, hide that tile's crop model (the giant sits on top; it mostly hides it anyway).

## [reply from weather] 2026-12-20 ✅ calling water_all_outdoor_soil() on the host every 30 game minutes while rain > 0.3.
