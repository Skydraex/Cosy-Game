# Farm & Build (`src/farm/`)

Entry: `farm_manager.gd` (`class_name FarmManager`) → node **`Farm`** under `WorldRoot` (group `farm`).
Plot claiming, soil beds, farming (till / plant / water / harvest, daily growth), decor build mode, chests,
beds to lie on (decor: there is no sleeping, SPEC v11), home crafting stations. Houses are **not** here (Housing team, SPEC v2 D).

## Co-op permissions (SPEC v7) — `farm_perms.gd`
Owner-set, per visitor (by character name), saved in `plots[id].perms` (`"_default"` = everyone without an entry; starts as Helper).
Flags: farm · place · move · remove · build · stations. Presets: Visitor (stations) · Helper (+farm) · Friend (+place, move) · Co-owner (all).
`Farm.can(pid, name, action)` is THE check (Housing calls it with "build"); the host enforces it on every request.
Anti-grief: removals by others go to the owner's Returned Items box (the remover never gets the item); placers may take back their own
things; the owner "sends back" visitors' items to the placer's box; activity log (200 entries); owner restore/undo of removals and moves by
others within one in-game day; owner gets a harvest share from helpers (default 50%, bonus seeds too) via their box; `push_visitor`;
banner on entering someone's plot. Returned boxes: `world.farm_returned[name]`, collected at any plot sign.

## Storage (SPEC v7.2 / v7.3)
One personal pool per character (`world.farm_storage[name]`), shown by ANY chest. Capacity (slots) = chests the character placed on their
own plot: Small 40 · Sturdy 80 · Ironbound 150 · Grand 250 · Starlight 400; each slot holds 999 of one item. Removing chests never
touches items; over capacity → take only; no chest → no access. Collector displays (Bug Terrarium, Aquarium, Gem Cabinet, Curio Shelf,
tiers holding 24/48/96 kinds, 999 each) store their category outside the pool, show one animated model per kind, are stocked only by
their placer, and hand their contents to the placer's pool when picked up.

## Build placement (SPEC v6)
Grid by default (0.5 m; fence ends snap together; rugs under furniture). **Z** toggles free placement (continuous position, wheel 5° /
Shift 1°), remembered for the session and shown in the hint. Soil beds always use the 2 m farm grid. Move mode: LMB carries an object, LMB
drops it (`move_building`, needs "move"). Build mode works on friends' plots where you have place/move/remove.

## Files
| file | what |
|---|---|
| `farm_manager.gd` | `FarmManager`: state, host-authoritative RPCs, tools/tiers/water, build + chest API, shared-clock growth tick, beds (lie down) |
| `crop_data.gd` | `CropData`: crop table, seed level gates, tool tier patterns / can capacity / speed |
| `build_catalogue.gd` | `BuildCatalogue`: every placeable (soil, stations, decor, furniture, fences) |
| `build_mode.gd` | `BuildMode`: ghost, snapping, rotate, place, pick up/move; `BuildMode.style_ghost(node, ok)` |
| `farm_plot.gd` | `FarmPlot`: view of one plot — sign, boundary posts/rope, tiles, placed objects |
| `crop_tile.gd` | `CropTile`: one 2 m soil tile (raw / tilled / watered soil + crop stage, ripe sparkle, harvest interactable) |
| `farm_perms.gd` | `FarmPerms`: flags, presets, defaults, summaries |
| `farm_building.gd` | `FarmBuilding`: placed object (model, collision, use: bed/chest/workbench/cooking/sit/well, lamp light) |
| `farm_sign.gd` | `FarmSign`: "For claim" / "<Name>'s Farm" signpost (claim, toggle friends-help) |
| `farm_models.gd` | `FarmModels`: model loading + Lookdev stylising + soft procedural soil/bed frames + fallbacks |
| `farm_fx.gd` | `FarmFx`: dirt puff, dust ring, water arc + splash, pop, ripe sparkle (CPUParticles3D) |
| `farm_overlay.gd` | `FarmOverlay`: build-mode hint bar + plot banner |
| `tile_highlight.gdshader` | rounded-rect pulsing outline (tile cursor, build footprint) |

## Public API (on the `Farm` node)
- `my_plot_id() -> int`, `claim_plot(pid)`, `plot_owner(pid)`, `plot_help(pid)`, `set_plot_help(pid, on)`, `can_help(pid, name)`
- `enter_build_mode(buildable_id := "") -> bool` ("" = move/remove mode), `exit_build_mode()`, `is_build_mode_active()`
- Storage: `get_storage()`, `storage_view(query, category, sort_by)`, `storage_capacity()`, `storage_used()`, `storage_put(inv_slot, qty)`,
  `storage_take(item_id, qty)`; chest-panel wrappers `get_chest/chest_put/chest_take`; signals `storage_changed`, `chest_changed`.
  Displays: `get_display`, `display_put`, `display_take`, `display_accepts`, `display_types`, signal `display_changed`.
- Permissions: `can`, `perms_for`, `apply_preset`, `set_perm`, `reset_perms`, `set_default_preset`, `set_harvest_share`, `known_visitors`,
  `get_log`, `restorable`, `restore`, `push_visitor`, `returned_items`, `collect_returned`; signals `perms_changed`, `log_changed`, `returned_changed`.
- Tools: `use_tool_with(player, item_id, silent)`, `harvest_with(player, pid, tx, tz)`, `pattern_tiles(player, item_id)`,
  `tool_tier(item_id)`, `water_level()`, `water_capacity()`, `get_water() -> {level, capacity}` (HUD), `refill_with(player)`,
  signal `water_changed(cur, cap)`.
- Beds/seats: `lie_down_with(player, bed)` (also used by Housing's starter bed), `is_lying()`, `get_up()`, `sit_with(player, seat)`
  — use the Animation team's `hv/bed_get_in → hv/bed_sleep → hv/bed_get_out` and `hv/sit_bench_*` clips.
- Host hooks: `water_all_outdoor_soil()` (Weather: rain), `bless_crops(days := 1.0, only_pid := -1)` (Events),
  `giant_crop_done(pid, tx, tz)` (Events; small crop hidden while `world.events.giant["pid:x,z"]` exists), (`skip_night()` is gone: SPEC v11).
- Quest signals (local player): `crop_planted(crop)`, `crop_harvested(crop, qty)`, `building_placed(id)`.
- Housing: `house_reserve_rect(pid)` (7×7 m at plot north-centre kept free), `is_area_free(pid, rect)`;
  placement respects `Housing.blocks_rect / is_area_blocked`; furniture may go inside a house (`Housing.is_inside`) at
  `Housing.floor_height(pos)`.
- Sounds via the Audio team's `Audio.play` (till, plant, watering, harvest, refill, build_pop, build_remove), soft-fail if missing.
- Low level (through host): `till/plant/water/harvest/clear_tile(pid, tx, tz[, crop])`, `place_building(...)`, `remove_building(pid, uid)`.
- `Events.plot_claimed`, `Events.build_mode_changed` are emitted.

## Soil & farming (SPEC v2 C)
Crops grow **only in soil the owner places**: `garden_plot` (1×1 tile), `garden_bed` (3×3), `quality_bed` (3×3, +25%
growth/day). They are bag items (shop / crafted) placed in build mode, snapped to the 2 m tile grid. Each soil tile must
be **tilled** before planting and is **re-tilled after a harvest** (regrowing crops keep their plant). Watered crops grow one
day when the shared clock passes 6:00 (host, `Events.time_changed`; see "Growth tick"); soil dries at that tick. Rain waters everything.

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
Soil (bag only): garden_plot, garden_bed, quality_bed (soft procedural log/stone frames, raw soil mounds). Stations: workbench, cooking_station (KayKit stove), chest (18 slots),
well (refill). Decor: windmill, scarecrow, lamp_post (lights at night), barrel, crate, flag, tent, wheelbarrow, fence,
fence_gate, hearth_lantern (lights at night), star_telescope. Furniture: bed (lie down), chair/couch (sit), table, rug (can sit under furniture), shelf, lamp, potted_plant.
Each entry has cost, footprint (metres), Building level, xp; footprints are re-measured from the real model.
Chest tiers: chest, chest_sturdy, chest_ironbound, chest_grand, chest_starlight. Displays: bug_terrarium, aquarium, gem_cabinet,
curio_shelf (+ _t2, _t3).
Build mode: the UI's build menu (B key, owned by UI — Farm has no B handler; it only registers the `build_mode` input action
the HUD listens to) / hammer → build menu / selecting a placeable item; LMB place, R rotate 90°, wheel ±15°, X or RMB pick up
(in move mode the picked object becomes the ghost → move), Z grid ⇄ free, Esc exit. Fence ends snap together.
Placing uses the item from your bag if you carry one, else the materials.
**Chests and collector displays are crafted-then-placed** (decision 2026-12-20): catalogue flags `item_only: true, source: "craft"`.
Craft them at a workbench (Gameplay recipes, groups "Storage"/"Displays", same costs and Building levels), then place the item
from the bag. Build mode never spends materials on them ("Craft a Small Chest at a workbench first"); the host refuses it too.
Soil and reward decor are `item_only` with source "shop" (default). `BuildCatalogue.need_item_text(id)` gives the hint line.

## Networking
Everything goes `_rq_*` (any_peer → host) → validate → mutate `GameState.world.plots[str(id)]` → `_apply_*`
(authority, call_local) on all peers; the actor gets `_apply_grant` (items/XP/toast/quest signal). Late joiners build from
the snapshot. World data: `{owner, help, tiles: {"x,z": {soil, tilled, crop, days(float), watered, q}}, buildings: {uid: {id, x, z, rot, owner, [store]}}}`.
JSON loads make ints floats — all readers cast.

## Plots: geometry seam + no claim step (SPEC v12 preparation)
Farm never reads Layout plot positions directly: `FarmManager.plot_count / plot_center / plot_rect / plot_at / tile_center / tile_at`
(static). Default = the four Layout plots; the instanced home-plot system sets `FarmManager.plot_provider` (object with
`plot_count()`, `plot_center(pid)`, optional `plot_at(pos)`) and calls `Farm.sync_plot_nodes()`. `Farm.ensure_home_plot(name)` (host)
gives a character their plot without a claim step. Open points with the Home-plots specialist are listed in team/inbox/farm.md (20:15).

## Beds: input while lying (playtest P5)
While lying the Player action is movement-LOCKED. Farm watches move / jump / interact input (`_lie_watch_input`) and turns it into
`get_up()`: the player is put back at the stand point beside the bed, plays the get-out clip, and only then can move.

## Growth tick (SPEC v11: shared MMO time, nobody can skip it)
Host only, driven by `Events.time_changed`. `world.farm_tick.morning` remembers the last 6:00 that was processed, so the tick runs
exactly once whenever the shared clock passes 6:00 (minute by minute or after a host time sync / load), never at midnight and never
because a player did something. At the tick watered crops gain one day (+ bed bonus) and all soil dries. Crops are the only thing
Farm ticks; the undo window for removals uses game minutes.

## Playtest pacing flag (v0.1: ON)
`CropData.playtest()` = `GameState.playtest` if core ever adds that property, else project setting `hearthvale/playtest`
(in project.godot, `[hearthvale] playtest=true`; missing = true). There is no sleep shortcut. ON: every crop has 2 growth steps and a
**watered** crop takes one step every `CropData.PLAYTEST_STAGE_MINUTES` = 300 game minutes = **5 real minutes** (timed per tile from
the moment it is planted + watered, tile field `gt`), so the first harvest is about 10 real minutes after watering; regrowing crops
come back after one step. A dry crop waits. The 6:00 tick only dries the soil (water again after 6:00). OFF: the SPEC table
above, growth only at the 6:00 tick. Switch off: `playtest=false` in project.godot, or
`ProjectSettings.set_setting("hearthvale/playtest", false)` at boot.

## Beds (decor only)
Interact "Lie down": `hv/bed_get_in` → `hv/bed_sleep` pose looping; interact again ("Get up") or move → `hv/bed_get_out`.
No time change, no save, no growth, no fade. The old sleep API (`sleep_with`, `is_bedtime`, `_rq_sleep`, `skip_night`) is removed.

## Tests
`tests/farm_perms_test.gd` — 2–4 simulated players (Farm._test_names / as_peer): every flag, presets, default, owner-only edits,
host enforcement, harvest share, move/remove/restore, returned boxes, log cap, undo window, push, storage pools (capacity sums, 999
stacks, over-capacity, removal keeps items, visitor isolation), displays, Z free placement, save/load + late-join snapshot, old-save migration.
Fast isolated harness (only Farm, optional real Player — immune to other teams' in-progress breakage):
`tools/godot.sh --headless res://tests/farm_iso.tscn -- --script=res://tests/farm_logic.gd`;
screenshots: `xvfb-run -a tools/godot.sh --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900
res://tests/farm_iso.tscn -- [--players=1] --script=res://tests/farm_steps.gd --shot=/tmp/x.png`.
`tests/farm_logic.gd` (claims, permissions, soil, growth, quality beds, regrow, rain, blessing, building, chests, fences,
save/load, 6:00 tick, playtest stage timer — ~110 checks), `tests/farm_steps.gd` (screenshots of a whole homestead + ghosts + night),
`tests/farm_tools.gd` (use_item → animation → tiles via the real Player, or `tests/farm_mock_player.gd` if missing).
**Real tool path** (QA blocker 2): `tests/farm_toolpath_test.gd` — real Player, hotbar selection, a left click
(`Player._do_interact(true)` → `Events.use_item` → `Farm._on_use_item` → `use_tool_with` → swing → `tool_impact` → host `_rq_tiles`) for
hoe, seeds and watering can, growth on the shared clock with the pacing flag, harvest through the interact focus, bed lie-down (no time skip), watchdog.
Never calls `farm.till()/plant()/water()/harvest()`. Isolated: `tools/godot.sh --headless res://tests/farm_iso.tscn -- --players=1
--script=res://tests/farm_toolpath_test.gd`; whole world (main.tscn): `tools/godot.sh --headless res://tests/farm_toolpath_full.tscn`.
Test authors: `Player.face_towards()` turns smoothly in physics frames — wait ~10+ physics frames (or until `Farm.target_tile(me)`
is the tile you want) before using a tool, or the aim is still on the neighbouring tile.

## Known gaps
- Furniture is placed on the plot ground only (no indoor placement until Housing exposes floors).
- hearth_lantern / star_telescope / soil_raw models pending from Art (procedural stand-ins in use).
- Chair sitting is a fixed 8 s loop then stand-up (Player has no "sit until you move" API for arbitrary seats yet).
- Water capacity uses the best can in the bag even if its Farming level is too high to use it.
