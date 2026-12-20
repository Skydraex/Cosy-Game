# Farm & Build (`src/farm/`)

Entry: `farm_manager.gd` (`class_name FarmManager`) → node **`Farm`** under `WorldRoot` (group `farm`).
Plot claiming, soil beds, farming (till / plant / water / harvest, daily growth), decor build mode, chests,
sleeping in beds, home crafting stations. Houses are **not** here (Housing team, SPEC v2 D).

## Files
| file | what |
|---|---|
| `farm_manager.gd` | `FarmManager`: state, host-authoritative RPCs, tools/tiers/water, build + chest API, sleep |
| `crop_data.gd` | `CropData`: crop table, seed level gates, tool tier patterns / can capacity / speed |
| `build_catalogue.gd` | `BuildCatalogue`: every placeable (soil, stations, decor, furniture, fences) |
| `build_mode.gd` | `BuildMode`: ghost, snapping, rotate, place, pick up/move; `BuildMode.style_ghost(node, ok)` |
| `farm_plot.gd` | `FarmPlot`: view of one plot — sign, boundary posts/rope, tiles, placed objects |
| `crop_tile.gd` | `CropTile`: one 2 m soil tile (raw / tilled / watered soil + crop stage, ripe sparkle, harvest interactable) |
| `farm_building.gd` | `FarmBuilding`: placed object (model, collision, use: sleep/chest/workbench/cooking/sit/well, lamp light) |
| `farm_sign.gd` | `FarmSign`: "For claim" / "<Name>'s Farm" signpost (claim, toggle friends-help) |
| `farm_models.gd` | `FarmModels`: model loading + Lookdev stylising + soft procedural soil/bed frames + fallbacks |
| `farm_fx.gd` | `FarmFx`: dirt puff, dust ring, water arc + splash, pop, ripe sparkle (CPUParticles3D) |
| `farm_overlay.gd` | `FarmOverlay`: build-mode hint bar + sleep fade |
| `tile_highlight.gdshader` | rounded-rect pulsing outline (tile cursor, build footprint) |

## Public API (on the `Farm` node)
- `my_plot_id() -> int`, `claim_plot(pid)`, `plot_owner(pid)`, `plot_help(pid)`, `set_plot_help(pid, on)`, `can_help(pid, name)`
- `enter_build_mode(buildable_id := "") -> bool` ("" = move/remove mode), `exit_build_mode()`, `is_build_mode_active()`
- `get_chest(uid) -> Array[18]`, `chest_put(uid, inv_slot, qty := -1) -> bool`, `chest_take(uid, chest_slot, qty := -1) -> bool`,
  `can_use_chest(uid)`, signal `chest_changed(uid)`. Chests open with `Events.open_panel("chest", {"chest_uid", "plot_id"})`.
- Tools: `use_tool_with(player, item_id, silent)`, `harvest_with(player, pid, tx, tz)`, `pattern_tiles(player, item_id)`,
  `tool_tier(item_id)`, `water_level()`, `water_capacity()`, `refill_with(player)`, signal `water_changed(cur, cap)`.
- Host hooks: `water_all_outdoor_soil()` (Weather: rain), `bless_crops(days := 1.0, only_pid := -1)` (Events), `skip_night()`.
- Quest signals (local player): `crop_planted(crop)`, `crop_harvested(crop, qty)`, `building_placed(id)`.
- Housing: `house_reserve_rect(pid)` (7×7 m at plot north-centre kept free), `is_area_free(pid, rect)`;
  if `Housing.is_area_blocked(pid, rect)` exists, placement respects it.
- Low level (through host): `till/plant/water/harvest/clear_tile(pid, tx, tz[, crop])`, `place_building(...)`, `remove_building(pid, uid)`.
- `Events.plot_claimed`, `Events.build_mode_changed` are emitted.

## Soil & farming (SPEC v2 C)
Crops grow **only in soil the owner places**: `garden_plot` (1×1 tile), `garden_bed` (3×3), `quality_bed` (3×3, +25%
growth/day). They are bag items (shop / crafted) placed in build mode, snapped to the 2 m tile grid. Each soil tile must
be **tilled** before planting and is **re-tilled after a harvest** (regrowing crops keep their plant). Watered crops grow one
day each morning (`Events.new_day`, host); watered resets daily. Rain waters everything.

| crop | days | regrow | yield | xp | Farming lvl |
|---|---|---|---|---|---|
| carrot | 2 | – | 1–2 | 10 | 1 |
| potato | 3 | – | 1–3 | 14 | 1 |
| onion | 3 | – | 1–2 | 14 | 2 |
| wheat | 3 | – | 2–3 | 12 | 2 |
| tomato | 4 | 2 | 2–3 | 18 | 4 |
| strawberry | 4 | 2 | 2–4 | 20 | 6 |
| corn | 5 | 3 | 1–2 | 26 | 8 |
| pumpkin | 6 | – | 1 | 45 | 10 |
Harvest also rolls an extra seed (base chance + 1%/Farming level). Till 2 XP, plant 3, water 1 per tile.

Tool tiers (`hoe`, `hoe_copper`, `_iron`, `_gold`, `_starsteel`; same for `watering_can`): tier needs Farming 1/3/6/10/15.
| tier | hoe | can | can capacity | anim time |
|---|---|---|---|---|
| 1 | 1 tile | 1 tile | 10 | 100% |
| 2 | 3 in a row | 3 in a row | 20 | 85% |
| 3 | 3×3 | 3×3 | 40 | 72% |
| 4 | 3×3 (fast) | 5×5 | 80 | 55% |
| 5 | 5×5 | 5×5 | ∞ | 45% |
Patterns start at the aimed tile and extend away from the player. Each watered tile uses 1 water; refill by using the can
while aiming at water or standing by the village well (World marker `well`) or a placed well (or interact "Refill").
Water level is saved in `GameState.profile.farm_water`.
Animations: hoe uses `Player.play_tool_swing("hoe", pos)` (+ `tool_impact`) when the player has it, else
`2H_Melee_Attack_Chop`; water `Use_Item`; plant `Interact` (seed bag); harvest `PickUp`; place `play_tool_swing("hammer")`
or `1H_Melee_Attack_Chop` with the hammer. Hold the mouse to keep working as you walk. A cursor highlights every tile the
tool will hit (cream = will work, red = won't).

## Build catalogue
Soil (bag only): garden_plot, garden_bed, quality_bed. Stations: workbench, cooking_station (KayKit stove), chest (18 slots),
well (refill). Decor: windmill, scarecrow, lamp_post (lights at night), barrel, crate, flag, tent, wheelbarrow, fence,
fence_gate. Furniture: bed (sleep), chair/couch (sit), table, rug (can sit under furniture), shelf, lamp, potted_plant.
Each entry has cost, footprint (metres), Building level, xp; footprints are re-measured from the real model.
Build mode: B (when no build menu UI opens) / hammer → build menu / selecting a placeable item; LMB place, R rotate 90°,
wheel ±15°, X or RMB pick up (in move mode the picked object becomes the ghost → move), Esc/B exit. Fence ends snap together.
Placing uses the item from your bag if you carry one, else the materials.

## Networking
Everything goes `_rq_*` (any_peer → host) → validate → mutate `GameState.world.plots[str(id)]` → `_apply_*`
(authority, call_local) on all peers; the actor gets `_apply_grant` (items/XP/toast/quest signal). Late joiners build from
the snapshot. World data: `{owner, help, tiles: {"x,z": {soil, tilled, crop, days(float), watered, q}}, buildings: {uid: {id, x, z, rot, owner, [store]}}}`.
JSON loads make ints floats — all readers cast.

## Sleep
Beds: "Sleep" from 18:00–6:00. The host sleeping (or everyone in the session) skips to 6:00 (fade); clients' requests
announce "X is ready for bed".

## Tests
`tests/farm_logic.gd` (claims, permissions, soil, growth, quality beds, regrow, rain, blessing, building, chests, fences,
save/load, sleep — ~110 checks), `tests/farm_steps.gd` (screenshots of a whole homestead + ghosts + night),
`tests/farm_tools.gd` (use_item → animation → tiles via the real Player, or `tests/farm_mock_player.gd` if missing).

## Known gaps
- Furniture is placed on the plot ground only (no indoor placement until Housing exposes floors).
- Giant crops event: hook not built yet (waiting for Events' API request).
- Watering-can level has no HUD widget yet (UI can listen to `water_changed`).
