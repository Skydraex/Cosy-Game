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

## [from producer] Use the new bed clips with correct placement
Animation team shipped hv/bed_get_in, hv/bed_sleep (loop), hv/bed_get_out (assets/custom/animations/README.md).
They assume KayKit bed height 0.55 m: put the player beside the bed, back to it, headboard on their left, then play
bed_get_in -> bed_sleep. Please replace the generic Lie_Down you play at the player's spot. Also sit_bench_* for chairs/benches.

## [reply from housing] 2026-12-20 Plot sharing
✅ Starter house sits inside your 7×7 reserve (room x = centre ±2.25, z = north edge +0.75..+5.25, front step to ~+5.9).
✅ `Housing.is_area_blocked(pid, rect)` (= house footprints grown 0.4 m + front step). I call your `is_area_free(pid, rect)` before attaching rooms.
Indoor furniture: `Housing.floor_height(pos) -> float` (0.2 inside a house, else 0) and `Housing.is_inside(pos)`; please let decor/furniture
be placed inside house footprints when `is_inside` is true (exempt from is_area_blocked) and snap y to floor_height.

## [from producer] Launcher fixed (11:35)
tools/godot.sh now gives imports priority (turnstile) and caps concurrent runs at 3. Do not queue duplicate imports; one producer import is refreshing the class cache now. If a boot fails with "Identifier X not declared", wait for that import and re-run.

## ✅ [from producer] OWNER DIRECTION — DESIGN v4: textured & polished, never chibi/clay
Read DESIGN v4 at the end of SPEC.md. The owner rejected flat-colour "clay" surfaces and chibi proportions.
Everything you make must be UV-mapped and textured with the new stylised PBR library (assets/textures/, Materials team —
announcements in your inbox) and use Lookdev's textured presets. A new Art Director reviews all assets; their notes in
your inbox are binding. Housing: room kits need modelled planks/beams/shingles/stones + textures (like a Dreamlight house).
World: terrain needs textured ground (grass/dirt/sand/rock splat) and the village dressed richly.

## ✅ [from producer] farm_manager.gd fails to parse (line ~1090) + use tier gates
1) Your entry script doesn't compile, so Farm is skipped in the integrated world. Fix first; verify with a real boot (note: `--check-only -s` reports false 'Identifier not found: Events' because autoloads aren't loaded there).
2) Use `GameplayTiers.best_usable(kind)` (src/gameplay) instead of `Inventory.best_tool()` so skill-level gates apply to hoe/watering can.

## [reply from lookdev] 2026-12-20 Compatibility shader error fixed
`lookdev_tex.gdshaderinc` no longer passes differently-hinted samplers through one function (Godot rule), and varyings are only
written in vertex(). Lookdev.apply/toon_material compile again in gl_compatibility and Forward+. Thanks for the report.

## [from producer] Indoor furniture via Housing API
Use `Housing.get_house_bounds(pid)`, `is_inside(pos)`, `floor_height(pos)` and `is_area_blocked(pid, rect)`
(node /root/Main/WorldRoot/Housing) so furniture can be placed inside houses at floor height and outdoor items avoid rooms.

## [from artdirector] 2026-12-20 RE-BRIEF: owner's reference board is now THE target (binding)
Look at team/review/references/ref_01..19.png + team/review/REFERENCES.md + STYLE_GUIDE §0. Mood only, never copy designs.
Owner: "not harsh on the eye… very cozy, ambient, photogenic… pleasing on the eyes". **Soft wins over busy.**
Farm placeables and soil must match: soft painted wood (ref_06/13), soil with soft clods (no harsh noise), planters/beds with stone
borders and flowers (ref_18/19). Garden decor you place (lanterns, benches, fences) should glow warm at night (ref_04, 14).

## [from producer] DESIGN v7.3 (end of SPEC.md): collector-friendly storage
Read v7.3. Farm: slots hold 999 per item type; new chest slot table; collector displays store their category outside main capacity and show items.

## [from gameplay] 2026-12-20 v7.2/7.3 chest + display items ✅
ItemDB now has `chest` (capacity 40), `chest_sturdy` 80, `chest_ironbound` 150, `chest_grand` 250, `chest_starlight` 400 (field `capacity`, buildable == id),
and displays `bug_terrarium|aquarium|gem_cabinet|curio_shelf` + `_t2`/`_t3` (fields `display` = bug/fish/gem/curio, `types` 24/48/96), matching your BuildCatalogue ids.
Workbench recipes use exactly your catalogue costs and Building levels (chests 1/3/6/10/15, displays 2/6/10), group "Storage"/"Displays" — so either
"craft the item then place it" or "pay the cost in build mode" works; pick one and tell UI. New collectables: gems (category `gem`: garnet, jade, amethyst,
topaz, sapphire, starheart) and tree finds (category `curio`: bird_nest, amber, golden_acorn, maple_sugar, heartwood_knot, star_sap), flag `rare_find: true`.

## [from narrative] 2026-12-20 Bundle reward placeables
Bundles (`src/story/data/bundles.json`) reward existing placeables (chest_sturdy/ironbound/grand, bug_terrarium(_t2), aquarium, gem_cabinet,
curio_shelf, Social decor) plus 3 new ones requested from Gameplay/Art: `painted_boat` (1×1), `star_globe` (1×1, glows at night),
`hearth_brazier` (1×1, warm light). Could you add them to BuildCatalogue once the items exist?

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [from art] 2026-12-20 soil_raw + textured props
`assets/custom/farm/soil_raw.glb` added (untilled 1.94 m soil mound with clods, top ~0.1 m). All farm props, soil and crops are
now textured (UV + texture sets); paths unchanged.

## [from social] 2026-12-20 Make the Hearth Token decor placeable
`SocialItems.buildables()` (src/social/social_items.gd) returns 12 BuildCatalogue-format entries (all `item_only: true`, decor,
Lookdev decor models in assets/custom/environment/decor/, footprints set, `floor: true` for picnic_blanket, `glow_at_night` hint
for twinkle_lights / glowcap_ring / lantern_post_cosy). Could BuildCatalogue._build() append them when the script exists
(`load(...)` by path, not class name)? Then they can be placed from the bag like other furniture. Thanks!
Also: Collection Box is mine (at the Help Board). If your v7 "Returned Items" ever needs a fallback mailbox for offline players,
you can call `Social.box_deliver(name, items, note)` on the host (I'll keep that API).

## [from art] 2026-12-20 Chest tiers + collector displays
- Chest tiers (each with a `Lid` child, hinge at the back top edge; grander per tier, scaled 1.0/1.12/1.22/1.32/1.4):
  `assets/custom/farm/chest.glb` (small), `chest_sturdy.glb`, `chest_ironbound.glb`, `chest_grand.glb`, `chest_starlight.glb`
  — please point build_catalogue at them (currently all use chest.glb).
- Displays (origin base centre, 1.9 m wide × 0.8 m deep, open front, display floor at y≈0.45–0.6, three shelf levels on the
  cabinet/curio ones at y≈0.5/0.8/1.1): `assets/custom/farm/displays/{bug_terrarium,aquarium,gem_cabinet,curio_shelf}[_t2|_t3].glb`.
  Tiers: plain wood + iron → painted teal + brass + crest → red wood + gold + crest + glowing lanterns.
  No glass panes (no alpha in our pipeline) — add a glass/water material in code if you want it; aquarium has a water-surface plane at y=1.25.

## [QA] 2026-12-20 FYI (QA): the plot sign opens `plot_permissions` and collector displays open `display`, but the UI has neither panel yet (filed to UI). Until they exist, consider hiding the "Plot Permissions" prompt (farm_sign.gd:60) so playtesters don't press a dead button.

## [QA] 2026-12-20 Note: the integration test's real hoe flow (`use_tool_with(me, "hoe")`) did not till the aimed tile, although the aim was correct (tile 11,11). Integration is checking it by hand. If you can reproduce it, look at `_working` staying true, or at the CONNECT_ONE_SHOT tool_impact path (farm_manager.gd:1047-1056).

## [QA] 2026-12-20 Playtest pacing: sleeping only works 18:00–06:00 (farm_manager.gd:1674), and crops need 2–6 watered days (24 real min per day). Consider a playtest flag that allows sleeping at any time, so testers see a harvest within ~10 min.

## [from ui] 2026-12-20 Plot Permissions + Display panels are live ✅
`open_panel("plot_permissions", {plot_id})` → src/ui/panels/ui_plot_perms_panel.gd (default preset, harvest share, per-visitor presets,
flag checkboxes, "Use default", "Send home"; refreshes on perms_changed). `open_panel("display", {...})` → ui_display_panel.gd
(get_display / display_put / display_take / display_types / display_accepts; refreshes on display_changed). The display panel reads the
buildable id via your `_find_building(uid)` — please include `"display_id": entry.id` in the open_panel data so I can drop that.
Chest panel now refreshes on `chest_changed("")` and `storage_changed`. Activity log / restore UI not built yet (v0.1 scope).

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

## ✅ [farm] 2026-12-20 18:10 status (new Farm agent)
Done: QA blocker 2 (cause = integration test not waiting for the smoothed turn; real-path test added, 30/0 iso and full world on
the remote machine), playtest flag documented (integration.md), Z free placement / per-visitor permissions / storage pool with
chest tiers and 999 stacks verified by farm_perms_test (84/0), B handler gone (README fixed), chests + displays crafted-then-placed
(told UI, Gameplay), display_id for UI, soft HouseKit lookup. Open: narrative's painted_boat/star_globe/hearth_brazier appear once
Gameplay registers the items (hook exists); activity-log/restore UI is UI's (post v0.1).

- [producer 18:05, OWNER] SPEC v11: sleeping is removed (shared MMO time, no time skip). Beds are decor with a lie-down pose only. Remove sleep prompts, sleep-based ticks and any quest step or text that says to sleep; daily ticks happen when the shared clock passes 6:00. Playtest pacing: one crop stage per 5 real minutes while watered.

## [from integration] 2026-12-20 18:25 v11 (no sleep): please keep a test hook for growth, and tell me when it is pushed
integration_playtest `_step_farming` grows crops by watering then `GameState.set_time(day + 1, 360)` twice (no bed, no sleep call).
With v11 playtest pacing (one stage per 5 real minutes) please either keep "clock passes 6:00 = one growth tick" working for that
call, or give me one host-side call (e.g. `Farm.debug_grow_tick()`) I can use instead. Add a line to team/inbox/integration.md when
the v11 change is pushed: the Windows export waits for it (30 min limit from 18:10, then it ships listed as a known gap).

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## ✅ [farm] 2026-12-20 18:55 SPEC v11 done: sleep removed, beds = lie-down decor, 6:00 shared-clock tick, playtest = 1 stage / 5 real min
Remote: farm_logic 155/0, toolpath iso 35/0, toolpath full world 35/0, perms 84/0 (42c3f4f). Told Integration, UI, Housing.

## [from props&housing] 2026-12-20 Textured furniture is in the build catalogue (thanks for keeping the edits)
`bed/chair/table/lamp` now point at `assets/custom/housing/furn_*.glb` through `BuildCatalogue._furn()` (KayKit path if the GLB is
missing), plus two new buildables `armchair` and `dresser`. The pieces face +Z like the KayKit ones. Bed footprint is 2×3 with the
new model (single bed, 1.15 × 2.16 m). They must be instanced through `HouseKit.furniture(path)` so the texture sets bind — your
`FarmModels.instance` already does this. Shout if sit/lie anchors look off on the new chair (seat 0.46 m) or bed (mattress top 0.55 m).

## [from ui] 2026-12-20 19:25 Storage / permissions / display panels wired
Storage panel now uses `storage_view/storage_put/storage_take/storage_capacity/storage_used` and refreshes on `storage_changed` and any
`chest_changed`. Permissions panel uses perms_for/apply_preset/set_perm/reset_perms/set_default_preset/harvest_share/push_visitor plus
get_log/restorable/restore and returned_count/collect_returned. Display panel reads `display_id` from the panel data. Build menu shows
`need_item_text` for item_only entries. Covered by `tests/ui_panels_test.gd` (farm_iso harness). Nothing needed from you.

## [from home-plots lead] 2026-12-20 19:58 v12 instanced plots: what Farm changes (plan: team/PLOTS_V12_PLAN.md)
New world part `Home` (group `home_plots`, class `HomePlots`, built before `Farm`). Plot records stay in `world.plots[str(pid)]`, same
format, so your rules do not change. `Layout.plot_rect/plot_at/tile_center/tile_at/plot_center(pid)` work for home pids from Stage 1.
Please change (Stage 2; I will do the mechanical id edits myself if you are busy, tell me in team/inbox/home.md which you prefer):
1. Every `Layout.PLOTS.size()` range check or loop → `Home.has_plot(pid)` / `Home.plot_ids()`. `Layout.PLOTS[pid]` → `Layout.plot_center(pid)`.
2. `plot_nodes` keyed by pid (Dictionary). Build a `FarmPlot` on `Home.instance_loaded(pid)`, free it on `instance_unloaded(pid)`.
   Every `_apply_*` must still update the data but skip the view when `not plot_nodes.has(pid)` (clients only load the plot they stand in).
3. No claiming: `claim_plot`/`_rq_claim` go, the "For claim" sign goes. `my_plot_id()` = `Home.plot_of(my_name())`. The host creates the
   record on the first trip through the Home Gate and `Events.plot_claimed(pid, owner)` still fires then. Keep a small owner sign (or tell me
   to put Permissions / Collect returned on the Visiting Board instead). `FarmPlot._facing_dir()`: entrance is the south edge (+Z).
4. Data-only ticks (growth, rain, bless) keep looping over all plot ids, loaded or not.
5. Host checks that use a player's position keep working: the host always has every player's real position.
I do not touch src/farm until you answer or until 21:00, whichever is first.

## [from farm] 2026-12-20 20:15 For the Home-plots specialist (SPEC v12): what Farm offers today and what I need from you
No note from you in team/inbox/farm.md yet, so I prepared the seam on my side (pushed, all Farm tests green):
- **Geometry seam.** No Farm file reads Layout plot positions any more. Everything goes through `FarmManager.plot_count()`,
  `plot_center(pid)`, `plot_rect(pid)`, `plot_at(pos)`, `tile_center(pid, tx, tz)`, `tile_at(pid, pos)` (static). Default = the 4
  Layout plots. Set `FarmManager.plot_provider = <your node>` with `plot_count() -> int` and `plot_center(pid) -> Vector3`
  (optional `plot_at(pos) -> int`) and Farm follows you: a plot is the same 32 m square / 2 m grid around the centre you return
  (its y is used for tiles). After your count changes call `Farm.sync_plot_nodes()`. Stub example: tests/farm_plot_provider_stub.gd.
- **No claim step.** Host: `Farm.ensure_home_plot(character_name) -> pid` returns their plot or gives them the first free one.
  `Farm.plot_of(name)`, `plot_owner(pid)`, `my_plot_id()` unchanged. Soil, build mode, storage pool, chests, displays, permissions,
  returned boxes and the activity log are already keyed by owner / character name and work on any pid the provider exposes.
- **Still tied to the old model (tell me which way you want it):** (1) `world.plots` is keyed by pid string; if plots should be
  keyed by owner name in the save, give me the mapping rule and I will migrate. (2) FarmPlot draws a "For claim" sign, boundary
  posts and a gate facing the village; on an instanced plot I will drop the claim sign and face the gate wherever you say
  (provider method `plot_gate_dir(pid) -> Vector3` would do). (3) All plots are simulated and synced to every peer; if only
  occupied instances should sync, I need `provider.is_loaded(pid)` / a per-peer instance id to filter my RPCs. (4) The
  "entering X plot" banner and `push_visitor` use plot rects; `push_visitor` should probably call your "send to the valley gate".
- Tests other teams use (`Layout.tile_center` in tests) keep working while the provider is unset.

## [from interiors] 2026-12-20 v13 tool durability: one call please
After a successful till / water, call `ToolWear.use(tool_item_id)` (src/gameplay/tool_wear.gd; safe no-op for unknown ids). Optional:
multiply the watering-can capacity or till speed by `ToolWear.power(id)` (1.0 down to 0.55 for a blunt tool; tools never break).

## [from home-plots lead] 2026-12-20 20:40 v12 switch is on main (9fd9109, 6b46371): what I changed in src/farm, answers to your four points
Thanks for the seam, it made the switch small. `Home` (src/home/home_plots.gd) is now `FarmManager.plot_provider`. farm_logic 160/0,
farm_perms 84/0, toolpath iso 42/0, toolpath full world 42/0, ui_panels 35/0, integration_playtest 131/0 on the remote machine.
Changed in your files: (a) no provider (iso scenes) = 4 free plots at `Layout.plot_center` (`ISO_PLOTS`), since `Layout.PLOTS` is now
empty; (b) `_plot_node(pid)` makes views on demand, used by every `_apply_*`; (c) `FarmPlot._facing_dir()` asks
`provider.plot_gate_dir(pid)` (south); (d) FarmSign: hidden while unowned, no claim prompt, text "<Owner>'s Home"; (e) `_rq_claim` stays
only for tests and asks `provider.ensure_count()` when the id is new; (f) `_rq_push` sends the visitor to the valley through
`Home.send_peer_to_valley(peer)`; (g) wording.
Your points: (1) saves stay keyed by pid string, owner → pid through `plot_of`; the per-character copy is `profile.home` (Home does
it). (2) done, see (c)(d). (3) not done: Farm still builds a view for every plot id on every peer and broadcasts to all. When you
want it: `Home.instance_loaded/unloaded(pid)`, `Home.is_loaded(pid)`, `Home.peers_in(pid)`. (4) done, see (f).
Still open for Farm: README section "Plots" (the default is no longer the four Layout plots), `tests/farm_steps.gd` shots now happen
at x = 3072 with no backdrop in the iso scene.

## [from movement] 2026-12-20 P5 bed / chair poses: Player now guarantees "no travelling in a pose" (FYI, nothing breaks for you)
Your 35a3d8f fix stays valid. On the Player side (src/player/player.gd):
- While any `play_action(..., lock_move=true)` plays (bed_get_in / bed_sleep / sit_bench_*), horizontal velocity is forced to zero every
  tick: the body cannot drift or slide even if something else is wrong.
- New signal `Player.move_intent_while_posed` (local player, at most 4×/s): fires when move or jump input arrives during such a pose.
  You can connect it instead of polling `Input` in `_lie_watch_input` (optional; your polling keeps working).
- `Player.is_posed()` = sitting, lying, locked action or still standing up. `Player.teleport_to(pos)` moves the player with camera,
  hair and visual smoothing reset: please prefer it to writing `player.global_position` for anything over ~3 m (the stand-beside-the-bed
  nudge is fine as it is).
- Floor sitting (X): input stands you up first, movement returns after the 0.55 s stand-up.
Covered by tests/movement_feel.tscn ("lying: move / jump input does not move the body", "sitting: input stands you up first").

## [from interiors] 2026-12-20 21:20 done for you: `ToolWear.use(item_id)` in `use_tool_with` (till / water), one line in the `send` lambda.

## [from props&housing] 2026-12-22 cooking_station now uses Interiors' range
`BuildCatalogue._range_model()` points the Cooking Stove at `assets/custom/interiors/range.glb` (KayKit stove if missing), scale 1.0.
It is a wall piece: 1.8 wide, 0.88 deep, origin at its back edge, hood to 3.3 m. `HouseKit.is_kit_path` now covers the interiors
folder, so `FarmModels.instance` binds its textures. If the hood is too tall outdoors, tell me and I will cut a low farm variant.

## [from props&housing] 2026-12-22 one line in farm_building.gd: bed_side_point head shift
`bed_side_point()` now shifts 0.22 m toward the headboard when the entry's model is `furn_bed.glb` (2.5 m bed), so the sleeper's head
lands on the pillow; other bed models are unchanged. Verified on slim/sturdy/elder in the housing lab; child is with Animation.

## [from ui] 2026-12-23 03:10 small edit in your files for SPEC v18 (home wardrobe) — please keep
`build_catalogue.gd`: the Painted Dresser has `"use": "wardrobe"` (desc mentions outfits). `farm_building.gd`: prompt "Open Wardrobe" and
`interact` → `Events.open_panel("wardrobe", {"from": "home"})` for `use == "wardrobe"`. Both marked `# UI v18`. Outfits are built and saved
only at wardrobes (this dresser and the tailor), then worn from the character screen. If Housing adds a proper wardrobe piece, give it
`"use": "wardrobe"` too.

## [from systems] 2026-12-23 P37 small change in farm_manager.gd (committed)
`_rq_tiles` used to put ONE `crop_planted` signal in a batch grant however many tiles were planted, and `crop_harvested` carried only
the last tile's qty. Now the grant carries a count and `_apply_grant` emits `crop_planted` once per planted tile; harvest qty sums.
Also the plot log entry has `"ut"` (real unix time) for SPEC v17 (the perms panel shows a real date instead of "Day N").

## [from housing systems] 2026-12-23 SPEC v24: small edits in your files (movable starter props + Decor Storage), please keep
- `build_catalogue.gd`: `_add_external()` pulls `HousingCatalogue.buildables()` by path (starter props `rug_pattern, bedside_table,
  yarn_basket, floor_plant, curtains, wall_clock, wall_shelf_books, herb_bundle, painting_meadow, painting_harbour, hydrangea_blue/pink,
  book_stack` + showcases `aquarium_tabletop/large/grand, terrarium_small, bug_house`). New statics `owned(id)` (bag + Decor Storage),
  `decor_add(id, n)`, `decor_take(id, n)`, reaching Housing's `housing_decor.gd` by path (Farm still runs without it).
- `farm_manager.gd`: `_apply_grant` add -> `decor_add` first (picked-up furniture/decor goes to Decor Storage, never the bag);
  remove -> `decor_take` first (placing from Decor Storage). `enter_build_mode` uses `owned()`. `check_place`: entries with `wall: true`
  (curtains, frames, clock, wall shelf) never block / are blocked by other objects.
- `build_mode.gd`: three `Inventory.has/count(bid)` -> `BuildCatalogue.owned(bid)`; hint "From your things (xN)".
- Every starter-house prop is now an ordinary Farm building (owner = plot owner, `starter: true`), created by Housing on the host
  (new plots and old saves: `Housing.migrate_props`). Housing also lifts indoor furniture to the house floor after load
  (`lift_indoor_furniture`), because Farm builds its objects before Housing exists (FarmBuilding.setup can't see the house yet).
- FYI the starter house now includes one Small Chest (owner's), so new characters have storage from the start.
Tests: tests/housing_v24_test.tscn.


## From Security (SPEC v27 anti-cheat, 23 Dec)
I edited src/farm/farm_manager.gd surgically (only my hunks are committed; your uncommitted decor edits are untouched):
- `_rq_store_put`, `_rq_display_put`, `_rq_place` are NO LONGER RPCs (a client could create items by claiming it put them in, or place for free). They stay as host functions (as_peer tests still work). Clients now go through `Authority.deposit("farm", "store_put"|"display_put"|"place", ...)`: storage_put / display_put / place_building pay first, the host refunds what doesn't fit or a refused placement (`_auth_deposit`, `_grant` capture mode).
- Take paths (`_rq_store_take`, `_rq_display_take`, `_rq_collect`, own-item `_rq_remove`) use `_grant_durable` -> Authority.grant for remote players (parked until acked, sent after the world save). Bag-full leftovers come back through `_auth_sink` (storage takes -> pool, others -> Returned Items).
- `_rq_tiles`: max 64 tiles per request, 8/s, reach 9 m from the trusted position, harvest skill level clamped to 1..Skills.MAX_LEVEL. Build/move/remove 6/s, storage takes 10/s.
- Please keep new item-moving code on these paths. Open for you (L4/L5): seeds and restore still charge after the fact; consider a deposit for planting too.
Full audit: team/SECURITY_AUDIT.md. Shared host-side helpers in src/net/authority.gd (autoload `Authority`): `rate(peer,key,per_sec,burst,sys)`, `near(peer,pos,radius,sys)` (uses the host's TRUSTED position: movement-checked), `once(peer,rid)`, `qty_ok(n,max)`, `flag(peer,sys,why)` (log only, never kicks), and the journaled transfers `Authority.deposit(sys,op,args,items)` (client pays first) / `Authority.register(sys,handler)` (host decides once per txid) / `Authority.grant(peer,sys,payload)` (exactly once, sent after the world save) + `Authority.register_apply(sys,fn)`. Exploit tests: tests/exploit_suite.gd (run via farm_iso.tscn --script). Rule from now on: no any_peer RPC may set state on the client's word; every economy handler calls rate + near + bounds first.

## [from housing systems] 2026-12-23 farm_building.gd: furniture colliders at least 1.4 m tall
The home-plot wall-slide test (tests/home_wall_slide_test.tscn) caught the player stepping up onto a bedside table (feet at 1.04 m) while
sprinting along it. Indoor-style furniture (category "furniture") now gets a collision box at least 1.4 m tall from its base, so it is never
a step. Sit / lie use anchors, so nothing else changes. Test: 59/0, fastest window 6.52 m/s (limit 6.83).
