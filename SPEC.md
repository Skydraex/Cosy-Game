# Hearthvale — build spec (read fully before writing code)

A cozy co-op life-sim in the spirit of Palia, built in **Godot 4.5.1 (GDScript, Forward+)** for a
Windows/Steam release. Players make a character (name + clothing), explore a 3D valley, gather
(woodcutting, mining, foraging, fishing, bug catching), claim a farm plot, farm crops, craft/cook,
and build on their plot — together with friends via co-op host/join (up to 8). No NPCs or story yet.

Project root: `/home/claude/hearthvale`. Godot binary: `/home/claude/tools/godot`.
**Always run Godot through `tools/godot.sh`** (it serialises access; several teams share the project).

```
tools/godot.sh --headless --import                     # re-import after adding assets
tools/godot.sh --headless --quit-after 2 res://scenes/main.tscn   # quick parse/boot check
tools/godot.sh --shot /tmp/x.png 6 --script=res://tests/my_steps.gd   # boot solo world, run steps, screenshot
```
`tests/smoke_test.gd` boots straight into a solo world (name "Tester", starting kit) — read it.
Look at your screenshots with the Read tool. Check stdout for `SCRIPT ERROR` / `ERROR` lines and fix all of yours.

## Ground rules for every team
1. **Own only your folder** (listed per team). Never edit another team's files, `project.godot`,
   `autoload/*`, `scenes/*`, `src/world/layout.gd`, or this spec. If you need a core change, write it
   in your final report under "Requests to core" and work around it meanwhile.
2. Build scenes **in code** (scripts creating nodes) rather than hand-written `.tscn` where possible;
   hand-written .tscn files break easily. Small .tscn wrappers are fine.
3. Need an input action? Add it at runtime if missing: `if not InputMap.has_action("x"): InputMap.add_action("x"); InputMap.action_add_event(...)`.
4. Unique `class_name`s only — use the names assigned to your team below (or prefix with your team).
5. Quality bar: this ships on Steam. Real models, real animations, polish, no placeholder cubes
   where a model exists, no debug prints left spamming, no errors in the log.
6. Asset licence: everything under `assets/kaykit` is CC0 (KayKit by Kay Lousberg). Custom assets are ours.
7. Write a short `README.md` in your folder: what's there, public API, known gaps.

## Core (already written — read these files)
- `autoload/events.gd` — signal bus (`Events.*`). Use it instead of hard references where possible.
- `autoload/net.gd` — ENet co-op. `Net.is_host()`, `Net.my_id()`, `Net.players`, `Net.local_player()`,
  `Net.register_player_node()`, `Net.peer_ready(peer_id)` (host only), `Net.send_chat()`.
- `autoload/game_state.gd` — profile (`GameState.profile = {name, appearance}`), shared `GameState.world`
  dict (time, nodes, plots…), clock helpers, save/load of world (host) and character (each client).
- `autoload/inventory.gd` — local player's 36-slot bag (first 9 = hotbar) + coins.
  `add/remove/count/has/best_tool(kind)/selected_id()/select(i)/add_coins/spend`.
- `autoload/skills.gd` — XP + levels for: woodcutting, mining, foraging, fishing, bug_catching,
  farming, building, cooking. `Skills.add_xp(skill, amount)`, `Skills.level(skill)`.
- `autoload/item_db.gd` — item registry, loads `src/gameplay/item_data.gd`. Field list in that file.
- `src/world/layout.gd` (`Layout`) — all shared coordinates: village, stations, plots, biomes, river.
- `scenes/main.gd` — app flow. UI calls `get_node("/root/Main").start_host(open_to_friends, world_name, load_existing)`,
  `.start_join(address)`, `.leave_to_menu()`. Main loads `src/ui/main_menu.tscn` for the menu.
- `scenes/world_root.gd` — builds the session by instancing each team's entry script as a child:
  `World`, `Resources`, `Farm`, `Players`, `HUD` (in that order) under `/root/Main/WorldRoot`.
  **Build from `GameState.world` in `_ready()`** — it is already populated on host and clients.

## Networking pattern (all world changes)
- Players' movement/animation: owned by their peer (MultiplayerSynchronizer, authority = peer id).
- World state (resource nodes, farm tiles, buildings, time) is **host-authoritative**:
  client calls `request_x.rpc_id(1, args)` → host validates, mutates `GameState.world`, broadcasts
  `apply_x.rpc(args)` with `@rpc("authority","call_local","reliable")`. The host's own requests go
  through the same path (rpc_id(1) to self works with call_local, or call the function directly when `Net.is_host()`).
- Grants (items/XP) for the gatherer: host → `grant.rpc_id(peer, ...)`, or the client grants itself
  after a successful apply (co-op trust is fine). Inventories/skills are client-owned.
- Late joiners get the full `GameState.world` snapshot before their world scene is built.
- Spawning: a client's world scene exists only after it calls `Net.notify_world_ready()` (done by
  WorldRoot). The host gets `Net.peer_ready(id)`; spawn/sync to that peer only after that
  (use MultiplayerSynchronizer `public_visibility=false` + `set_visibility_for(id, true)` on ready).

## Interaction contract (player ⇄ everything)
Interactables are nodes in group **`interactable`** with:
- `get_interact_text(player) -> String` — e.g. `"Chop Oak Tree"`; `""` = not available right now.
- `interact(player) -> void` — do the thing (usually: `await player.play_action(...)`, then request).
- optional `get_interact_position() -> Vector3` (default `global_position`), `interact_radius() -> float` (default 2.6).
The player script picks the nearest valid interactable roughly in front within range, shows the prompt
via `Events.interact_prompt.emit("[E] Chop Oak Tree")`, emits `Events.interact_focus_changed(node)`,
and calls `interact(player)` on **E** or **left click**. Left click with no focus →
`Events.use_item.emit(Inventory.selected_id(), player)` (farm tools, seeds, food, placing).

**Player API** (class `Player`, script `src/player/player.gd`, in group `player`; local one in `local_player`):
- `peer_id: int`, `display_name: String`, `is_local() -> bool`
- `play_action(anim: String, duration: float = -1, held_model: String = "", lock_move := true) -> void`
  — awaitable; plays a KayKit animation (and shows a held tool model in the right hand) on **all peers**;
  returns when done. `duration -1` = clip length. Loops the clip if duration > clip length.
- `is_busy() -> bool`, `cancel_action()`, `face_towards(world_pos: Vector3)`
- `set_appearance(appearance: Dictionary)` — applies + syncs to everyone + saves into GameState.profile.
- `get_aim_point() -> Vector3` — point ~1.6 m in front of the feet on the ground (farm tile targeting).
- `set_input_locked(bool)` — UI panels lock movement/camera while open.
- `emote(name)` — "wave" (Cheer), "sit" (Sit_Floor_Down/Idle).

**KayKit animation names** (all characters share the rig): Idle, Walking_A/B/C, Running_A/B, Jump_Start,
Jump_Idle, Jump_Land, 1H_Melee_Attack_Chop, 1H_Melee_Attack_Slice_Horizontal, 1H_Melee_Attack_Slice_Diagonal,
1H_Melee_Attack_Stab, 2H_Melee_Attack_Chop, 2H_Melee_Attack_Slice, 2H_Melee_Idle, 1H_Ranged_Aiming,
1H_Ranged_Shoot, 1H_Ranged_Reload, 2H_Ranged_Aiming, Spellcast_Raise, Spellcast_Long, Spellcasting, Cheer,
Interact, PickUp, Use_Item, Throw, Sit_Floor_Down/Idle/StandUp, Sit_Chair_Down/Idle/StandUp, Lie_Down/Idle/StandUp,
Dodge_*, Hit_A, Block, Unarmed_Idle, Death_A …
**Skill → animation map (use these so everything matches):**
| action | animation | held model |
|---|---|---|
| chop tree | 1H_Melee_Attack_Chop (loop per hit) | assets/custom/tools/axe.glb |
| mine rock/ore | 2H_Melee_Attack_Chop | assets/custom/tools/pickaxe.glb |
| forage / pick up / harvest | PickUp | — |
| till soil | 2H_Melee_Attack_Chop | assets/custom/tools/hoe.glb |
| water crops | Use_Item | assets/custom/tools/watering_can.glb |
| plant seeds | Interact | assets/custom/farm/seed_bag.glb |
| fishing cast → wait → reel | 1H_Ranged_Shoot → 1H_Ranged_Aiming (loop) → 1H_Ranged_Reload | assets/custom/tools/fishing_rod.glb |
| bug net swing | 1H_Melee_Attack_Slice_Horizontal | assets/custom/tools/bug_net.glb |
| build / place | 1H_Melee_Attack_Chop | assets/custom/tools/hammer.glb |
| craft / cook | Interact (loop) | — |
| eat | Use_Item | the food model |
| wave / sit | Cheer / Sit_Floor_Down | — |

## Canonical item ids (everyone uses exactly these)
- Tools (tier 1): `axe, pickaxe, hoe, watering_can, fishing_rod, bug_net, hammer`
- Seeds: `seed_carrot, seed_tomato, seed_potato, seed_wheat, seed_pumpkin, seed_strawberry, seed_corn, seed_onion`
- Crops: `carrot, tomato, potato, wheat, pumpkin, strawberry, corn, onion`
- Resources: `log, plank, stone, copper_ore, iron_ore, gold_ore, crystal, copper_bar, iron_bar, gold_bar, fiber`
- Forage: `mushroom, wild_berries, wildflower, sweet_herb`
- Fish: `minnow, trout, bass, carp, salmon, koi`
- Bugs: `butterfly, beetle, dragonfly, ladybug, firefly, moth`
- Food (cooking): `grilled_fish, veggie_stew, baked_potato, berry_pie, mushroom_soup, pumpkin_soup`
- Buildables (category furniture/building, placed with the hammer in build mode): see Farm team's
  catalogue; item id == buildable id, e.g. `house_cottage, house_farmhouse, windmill, well, fence, fence_gate,
  chest, workbench, cooking_station, scarecrow, lamp_post, bed, chair, table, couch, rug, shelf, lamp,
  potted_plant, barrel, crate, flag, tent, wheelbarrow`.
- Icons: `res://assets/icons/<item_id>.png` (128×128, transparent). Art team renders them.

## Custom models (Art team delivers exactly these paths; others reference them)
All `.glb`, KayKit style: chunky low-poly, flat/gradient colours, bevelled edges, origin at base centre,
+Y up, facing -Z, real-world scale (character ≈ 2.4 m tall in KayKit units? measure a KayKit character and match).
- `assets/custom/tools/`: axe, pickaxe, hoe, watering_can, fishing_rod, bug_net, hammer (origin at grip, shaft along +Y)
- `assets/custom/crops/`: `<crop>_stage0..3.glb` for carrot, tomato, potato, wheat, pumpkin, strawberry, corn, onion
  (stage0 sprout, 1 young, 2 growing, 3 ready to harvest) and `<crop>_item.glb` (produce item)
- `assets/custom/farm/`: soil_tilled, seed_bag, fence, fence_gate, chest, scarecrow, lamp_post, workbench, sign
- `assets/custom/nodes/`: ore_copper, ore_iron, ore_gold, ore_crystal (rock with veins), rock_stone,
  berry_bush, berry_bush_empty, mushroom_cluster, flower_patch, herb_patch, fiber_grass, stump
- `assets/custom/fish/`: minnow, trout, bass, carp, salmon, koi (+ bobber.glb)
- `assets/custom/bugs/`: butterfly, beetle, dragonfly, ladybug, firefly, moth — wings as separate child
  meshes named `WingL`, `WingR` so code can flap them
- `assets/custom/items/`: log, plank, stone, copper_ore, iron_ore, gold_ore, crystal, copper_bar, iron_bar,
  gold_bar, fiber, mushroom, wild_berries, wildflower, sweet_herb (small pickup-size)
Food models: reuse `assets/kaykit/restaurant/*` (e.g. food_stew, stew_bowl) where they fit.

## KayKit assets available (res://assets/kaykit/…)
- `characters/` Knight, Barbarian, Mage, Rogue, Rogue_Hooded .glb — same rig (bones incl. `handslot.r`,
  `handslot.l`, `head`), 76 animations each, separate meshes per part (`*_Head`, `*_Body`, `*_ArmLeft/Right`,
  `*_LegLeft/Right`, `*_Hat/Helmet`, `*_Cape`) + weapon meshes (hide those).
- `character_items/` weapons, mugs, books…
- `medieval/buildings/<colour>/building_*` (home_A/B, market, well, windmill, tavern, blacksmith, lumbermill,
  watermill, mine, church…), `medieval/decoration/nature/` (trees A/B single+clumps, cut stumps, rocks A–E,
  hills, mountains, clouds, water plants/lilies), `medieval/decoration/props/` (barrel, crates, sacks, tent,
  wheelbarrow, flags, buckets, ladder, pallet, resource_lumber, resource_stone), `medieval/tiles/` (hex tiles)
- `furniture/` beds, chairs, tables, couches, rugs, shelves, lamps, cacti, picture frames, books
- `restaurant/` food & ingredients (carrot, tomato, potato, onion, lettuce, stew, burger…), stoves, pots, crates of veg

## Teams, folders, entry points, class names
| team | folder | entry (child of WorldRoot) | class_names |
|---|---|---|---|
| Art | `assets/custom/`, `assets/icons/`, `tools/art/` | — | — |
| World | `src/world/` (except layout.gd) | `world_builder.gd` → node `World` (group `world`) | WorldBuilder, Terrain*, Sky* |
| Player | `src/player/` | `player_manager.gd` → node `Players` | Player, CharacterModel, PlayerCamera |
| Gameplay | `src/gameplay/` | `resource_manager.gd` → node `Resources` | ResourceNode, Shop, Crafting, Recipes, StartingKit, Sfx, Fishing*, Bug* |
| Farm & Build | `src/farm/` | `farm_manager.gd` → node `Farm` | FarmPlot, Crop*, BuildCatalogue, BuildMode |
| UI | `src/ui/` | `hud.gd` → node `HUD` (CanvasLayer) + `main_menu.tscn` | Ui* |

### Cross-team APIs (implement exactly; others call these)
- **World** (`/root/Main/WorldRoot/World`): `height_at(x: float, z: float) -> float`, `is_water(x, z) -> bool`,
  `get_spawn_points(kind: String) -> Array[Vector3]` for kinds `tree, rock, ore_copper, ore_iron, ore_gold,
  ore_crystal, berry_bush, mushroom, flower, herb, fiber, fish_spot, bug`; deterministic (Layout.SEED).
  Terrain has collision. Keep Layout's village, plots and station spots flat at y=0 and clear of scenery.
  Sun/moon/sky follow `GameState.hour_float()`; night is dark-blue but playable; `is_night() -> bool`.
- **CharacterModel** (`src/player/character_model.gd`, Node3D, usable standalone e.g. in UI previews):
  `const OPTIONS` — Dictionary describing appearance categories → list of `{id, label}` and colour slots →
  palette list; `set_appearance(d: Dictionary)`, `get_appearance() -> Dictionary`, `static default_appearance()`,
  `static random_appearance()`, `play(anim: String, loop := true)`, `set_held(model_path: String)`.
- **Gameplay**: `StartingKit.give()` (static; fills Inventory for a new character), `Recipes.all() -> Array`
  of `{id, station: "workbench"|"cooking", inputs: {item: qty}, output: {item, qty}, skill, xp, level}`,
  `Crafting.craft(recipe_id) -> bool`, `Shop.buy(item_id, qty) -> bool`, `Shop.sell_slot(slot_index, qty) -> bool`,
  `Shop.sell_price(item_id) -> int`. Shop stall/wardrobe/workbench/cooking interactables open UI with
  `Events.open_panel.emit("shop"|"wardrobe"|"crafting", {"station": "workbench"|"cooking"})`.
  `Sfx.play(name: String, pos = null)` procedural sounds (chop, mine, pickup, splash, coin, level, ui_click, step…).
- **Farm**: `BuildCatalogue.all() -> Array` of `{id, name, category, cost: {item: qty}, model, footprint: Vector2i, level}`,
  `get_node(".../Farm").enter_build_mode(buildable_id)`, `.exit_build_mode()`, `.my_plot_id() -> int` (-1 none),
  `.claim_plot(plot_id)`.
- **UI**: opens panels on `Events.open_panel`; shows `Events.toast`, `interact_prompt`, XP popups, hotbar,
  clock, coins. Panels: inventory (Tab/I), skills (K), build menu (B), pause (Esc), chat (Enter), shop,
  wardrobe, crafting. While any panel is open: release mouse, `player.set_input_locked(true)`.

## Look & feel
Palia-like: soft, warm, saturated, stylised. Golden-hour light, soft shadows, SSAO, gentle fog, glow.
UI font: use a rounded friendly font (bundle a free one from Google Fonts via npm if needed, e.g. `@fontsource/fredoka`;
the npm registry is reachable, most other sites are not). Cream/wood/leaf palette, rounded panels.

---
# DESIGN v2 — owner's direction (overrides anything above that conflicts)

Target feel: **a mix of Palia and Disney Dreamlight Valley**. Cozy, stylised, fluid, *not realistic*.
First result needn't be fully polished, but these are requirements.

## A. Animation feel (Player team owns; everyone uses it)
- Disney-like: fluid, exaggerated, readable. Every tool action has **anticipation → fast strike → impact → follow-through/settle**.
  Use AnimationTree time-scale curves (slow wind-up, fast strike), 0.15–0.25 s crossfades, a ~60 ms **hit-stop** on impact,
  a small camera kick, and a tool swing trail. Squash/stretch on jump landings; secondary motion on capes/hats/hair
  (SpringBoneSimulator3D is in Godot 4.5) and an idle-breathing/look-around layer.
- The **tool must sit correctly in the hand and travel with the swing**: the axe head arcs into the trunk, the pickaxe
  point strikes the rock, the rod whips forward on cast. Per-tool grip offsets/rotations, verified in screenshots mid-swing.
- New API on Player: `play_tool_swing(kind: String, target_pos: Vector3) -> void` (awaitable): faces the target, plays the
  right swing for kind (axe/pickaxe/hoe/hammer/net), emits signal `tool_impact` at the impact frame (gatherables spawn
  chips/sparks/damage on that signal, not on a timer). Keep `play_action` for everything else.

## B. Tiered progression (Gameplay team owns data + nodes; Art team makes the models)
Five tool tiers. Tier N needs the skill level below to **craft** (workbench) and to **use**:
| tier | name | skill level | materials (indicative) |
|---|---|---|---|
| 1 | Worn (starter) | 1 | — |
| 2 | Copper | 3 | copper_bar, oak_log |
| 3 | Iron | 6 | iron_bar, maple_log |
| 4 | Gold | 10 | gold_bar, elder_log, crystal |
| 5 | Starsteel | 15 | starsteel_bar, elder_log, crystal |
Item ids: `<tool>` (tier 1) then `<tool>_copper`, `<tool>_iron`, `<tool>_gold`, `<tool>_starsteel` for each of
`axe, pickaxe, fishing_rod, bug_net, watering_can, hoe` (hammer stays single). Each tier has its **own model look**
(Art team: distinct heads/colours/trim per tier — copper orange, iron grey-blue, gold, starsteel glowing blue-violet).
Higher tiers: faster swings (fewer hits), better yields, and unlock harder nodes.
- **Trees** (Woodcutting): birch (tier1, L1 → `log`), oak (tier2, L3 → `oak_log`), maple (tier3, L6 → `maple_log` + `maple_sap`),
  elder (tier4, L10 → `elder_log`), starwood (tier5, L15 → `starwood_log`, rare, glowing). Visually distinct species.
- **Rocks** (Mining): stone (t1 → stone), copper (t1, L1 → copper_ore), iron (t2, L3), gold (t3, L6), crystal (t4, L10),
  starstone (t5, L15 → starsteel_ore). Smelt bars at the workbench (or a furnace): copper_bar, iron_bar, gold_bar, starsteel_bar.
- **Fish** by rod tier: t1 minnow, carp, perch; t2 trout, bass; t3 salmon, catfish; t4 koi, sturgeon; t5 moonfish (night), sunscale (rare).
- **Bugs** by net tier: t1 ladybug, butterfly; t2 beetle, dragonfly; t3 moth (night), firefly (night); t4 jewel_beetle; t5 starwing.
- Trying a node above your tool tier → friendly toast "You need a Copper Axe (Woodcutting 3) for Oak".
- Shop sells tier-1 tools + seeds + soil + blueprints; higher tiers are **crafted** at the workbench (recipe unlocks at the level).

## C. Farming tiers + soil (Farm team)
- You can **only plant in soil you place**. Buy `garden_plot` (1×1 tile soil patch) and `garden_bed` (3×3 raised bed) at the
  shop (and craft `quality_bed` 3×3 later: grows 25% faster). Place them on your plot in build mode (grid-snapped).
- Tiles in soil must be tilled before planting and re-tilled after harvest. Hoe tiers till 1 / 3 / 3×3 / 3×3 fast / 5×5 tiles.
- Watering can tiers water 1 / 3 in a row / 3×3 / 5×5 / 5×5 instant, with fewer refills needed (can capacity 10/20/40/80/∞;
  refill at water or the well). Shorter animation per tier.
- Farming level gates seed types (shop shows locked seeds): carrot/potato L1, onion/wheat L2, tomato L4, strawberry L6, corn L8, pumpkin L10.

## D. Housing = blueprints (NEW Housing team, `src/housing/` + `assets/custom/housing/`)
- Every newly claimed plot already has a **basic starter house** (a cozy furnished 3×3 room with a door).
- Players buy **room blueprints** at the shop: `blueprint_room_3x3`, `blueprint_room_5x5`, `blueprint_room_10x10`
  (+ coins/materials to construct), and **attach** them to existing rooms at doorway connectors (snap preview, like Palia).
  No wall-by-wall building. House grid unit = 1.5 m (3×3 → 4.5 m square, 10×10 → 15 m).
- Rooms are hand-designed modular kits that look decorative and well-built (timber frame, stone base, plaster, shingled
  roof, windows with flower boxes, chimney, porch light), with a few style/colour variants per room.
- Houses are **enterable**: real interior floors/walls, the roof and camera-facing walls fade/cut away when you're inside,
  and furniture can be placed indoors. Doors open on approach.
- Farm team's build mode keeps decor/furniture/fences/soil/stations; **houses come only from Housing**.

## E. Art direction — "semi-Disney fantasy", never blocky (everyone)
Palia × Dreamlight Valley: soft, rounded, whimsical fantasy. Nice to spend hours in. Not realistic, not boxy.
- **Shapes:** rounded, organic silhouettes; generous bevels and subdivision; gentle curves and slight asymmetry/"hand-made"
  wobble (leaning chimneys, curved rooflines, bulging timber, round doors and windows). No hard cubes or flat-sided slabs.
  Assets that read as blocky (incl. some KayKit pieces) get replaced or softened.
- **Foliage:** fluffy, clumpy canopies built from overlapping blobs with **normals transferred from a sphere/proxy**
  (the soft "painted tree" look), with a foliage shader (wind sway, subsurface-ish backlight, colour variation).
  Lush grass, flowers, ivy and moss on stone.
- **Materials:** soft stylised shading. A shared toon/painterly ramp shader (Look-dev team: `src/lookdev/`) with
  gentle 2–3-band diffuse ramp, warm rim light, subtle painted noise and gradient tints. Saturated but harmonious palette:
  warm creams, honey woods, sage and moss greens, dusty rose and teal roofs, sky blues; no muddy greys.
- **Light:** golden, warm key light; soft cool shadows; bloom on emissive things (lanterns, crystals, starsteel);
  light depth fog and aerial perspective; gorgeous sunsets; magical blue nights with fireflies.
- **Buildings and decor** feel like a fantasy storybook village: timber frame and plaster, mossy stone bases, shingle
  or thatch roofs with curves, round windows, flower boxes, hanging lanterns, banners, crooked fences, wells with
  little roofs, market stalls with striped awnings.

---
# DESIGN v3 — a living world (owner's direction)
Read `team/ROSTER.md` (who owns what + inbox rules) and `team/MARKERS.md`.
- **Map scope now:** the plots area, the village hub and the waters are finished start-to-finish and beautiful.
  Forest/quarry/meadow are playable and pretty but can be lighter for now. Include **secret passages** (e.g. a cave
  behind a waterfall, a tunnel under a hill to a hidden glade, a sunken garden) and quest locations.
- **Fishing:** bait tiers (worm → cricket → glow grub → star lure → moonbait) needed for higher-tier fish; **rare
  bubbling pools** appear and move around the waters — casting into one gives higher-tier/rare fish by default.
- **Villagers (8–10)** with personal stories, homes, jobs, daily schedules by game hour (work, lunch, tavern evenings,
  sleep), routes on paths, NPC-to-NPC conversations with speech bubbles, reactions to weather/events, friendship levels,
  gifts. Never random wandering.
- **Main quest line** (chapters) + side quests from villagers; journal + tracker.
- **Random world events** that fit a cozy valley (host-driven, announced, co-op friendly).
- **Weather:** clear, cloudy, rain, storm, fog, windy, rainbow after rain; affects fish/bugs/NPCs. The **sun visibly arcs**
  across the sky; nights are dark and moody but the player can always see (moonlight, lanterns, a soft light near the player).
- **Ambient life:** bugs flying, critters on the ground (rabbits, squirrels, hedgehogs, frogs, ducks), birds flying over
  and landing, fish jumping. It must feel alive even when you're alone.

---
# DESIGN v4 — TEXTURED & POLISHED, Disney-cozy (owner's direction, overrides earlier art notes)
The owner rejected the current look: buildings "look like they're made of clay", characters look chibi.
**Nothing chibi. Nothing untextured.** Target: Disney Dreamlight Valley / Palia — stylised, warm, rich, *textured*, polished.
- **Every surface is textured.** Stylised hand-painted PBR: albedo with painted value variation, edge highlights and
  grime in crevices; tangent-space normal maps; roughness; AO. Wood shows grain and plank seams; stone shows individual
  stones with mortar; roofs show individual shingles/thatch strands; plaster shows subtle mottling and cracks; metal shows
  hammered texture and wear; fabric shows weave/knit; foliage shows leaf clusters. No flat single-colour surfaces.
- **Geometry carries detail:** individual planks, beams, shingles, stones, window frames, door hardware, trims,
  bevelled edges catching light; slight irregularity. Buildings dressed with ivy, signs, awnings, lanterns, flower boxes,
  crates, barrels, clutter.
- **Texture library** (Materials team, `assets/textures/`): tileable 1024–2048 px sets (albedo/normal/roughness/AO)
  + trim sheets for wood planks, beams, shingles (clay, slate, wood), thatch, plaster, cobble, fieldstone, brick, metal,
  fabrics, leather, rope, bark per tree species, ground (grass, dirt path, sand, rock). Made procedurally in Blender and
  baked, in a hand-painted Disney style. Every model team UV-unwraps and uses these.
- **Shaders** (Lookdev): stylised PBR that respects normal/rough/AO maps, keeps the soft painterly light, and adds
  colour richness. No "clay" look.
- **Art Director** reviews every asset against this bar; their feedback in your inbox is binding.

---
# DESIGN v5 — resource nodes: scenery vs gatherable, shared harvest window, respawn (owner's direction)
- **Not every tree is cuttable.** Large "world trees" around the village, paths and edges are scenery (World team) and can
  never be cut, so the valley never looks barren. Gatherable trees are distinct by species/tier and show a prompt.
- **Shared harvest window.** When a node is depleted (tree felled, rock broken, rare fishing pool exhausted), it does NOT
  vanish immediately: it enters a ~60 real-second grace period (visibly felled log / cracked rock / fading pool) during which
  every OTHER player who hasn't harvested it yet can take their own full harvest once. Then it despawns for everyone.
- **Respawn timer** after despawn (host-authoritative, saved in GameState.world, replicated): trees ~1 in-game day (higher
  tiers longer), rocks ~1 day, forage next morning, rare fishing pools re-appear elsewhere after 1–2 in-game hours. Respawn
  pops in with a gentle grow animation when no player is standing on it.
- Applies to everything that can be cut, mined or fished. Tunables in one table per team.

---
# DESIGN v6 — build placement: grid by default, Z for free placement (owner's direction)
Build mode snaps to a grid by default (0.5 m for decor/furniture; edge/surface snapping where sensible). **Z toggles free
placement** (no grid, continuous position, free rotation with the wheel). Validity/collision/plot rules still apply.
Soil beds always use the 2 m farm grid; housing rooms always snap to doorway connectors (Z doesn't apply to them).

---
# DESIGN v7 — co-op plot permissions (owner's direction): generous with friends, impossible to grief
Each plot OWNER (not the session host) sets permissions **per visitor**, keyed by character name (persists across sessions;
saved in GameState.world.plots[id].perms = {name: {...}, "_default": {...}}). Enforced on the HOST for every request.
**Permission flags** (each on/off per person):
  farm (till/plant/water/harvest) · place (put down own items/furniture/decor) · move (reposition existing objects) ·
  remove (pick up objects) · storage (take from chests; putting in is always allowed) · build (attach/remove house rooms) ·
  stations (use workbench/stove on the plot — default on)
**Presets** (one click, then fine-tune): Visitor (look + stations) · Helper (+farm) · Friend (+farm, place, move) ·
  Co-owner (everything). Default for players you've never set: **Helper**. Owner can change the default.
**Anti-grief by design (so permissions can stay generous):**
- Anything a visitor removes/picks up goes back to the **owner** (Returned Items box on the plot), never to the visitor's bag.
- Visitors' own placed items stay owned by them: the owner can send them back (to the placer's mailbox/returned box), not delete them.
- **Activity log** per plot (last ~200 actions: who, what, when) viewable by the owner.
- **Undo/restore**: owner can restore anything removed or moved by others in the last in-game day with one click.
- Harvests by helpers give produce to the helper but the owner gets a share (default 50%, owner-adjustable); seeds/soil stay the owner's.
- Owner can kick a visitor off the plot area (gentle push to plot edge) and revoke instantly; changes apply live.
UI: "Plot Permissions" panel from the plot sign or the Pause menu → My Plot: list of session players + known visitors, presets,
per-flag toggles, default preset, activity log, restore list. Visual cue: entering someone's plot shows "<Owner>'s Farm —
you can: farm · place · move" banner.

---
# DESIGN v8 — player requests & trading booths (owner's direction)
**Help Board (requests):** a board in the village. A player posts a request for items (item, qty, optional coin tip; max 3
active per player). Anyone can fulfil it (fully or partly) at the board: items go into the requester's **Collection Box at the
board** (works even if the requester is offline / in another session of the same world). Helpers are rewarded: the tip +
**Hearth Tokens** (community currency) + a small friendship-style "Neighbourliness" reputation; tokens buy exclusive cozy
cosmetics/decor at a token vendor. Requests expire after 3 in-game days (items/tips refunded). Daily caps stop farming tokens
off your own alt/friends (can't fulfil your own; tokens per helper per day capped). Host-authoritative, saved in world.
**Trading Post:** trading ONLY happens at trading booths (a cosy market pavilion in the village with 3–4 booths; maybe a
second post by the pier) so players gather there. Two players at the same booth → trade window: each offers items + coins;
both press **Lock**, then **Confirm**; ANY change unlocks both sides (anti-scam); host performs the swap atomically and
validates inventories; trade log. Cancel any time. Also: friends can browse each other's offer at a booth ("shop stall" mode
optional, later).

---
# DESIGN v7.1 — chests are personal (owner's direction; overrides v7 "storage" flag)
Every chest shows ONLY the opening player's own items. Chest contents are stored per (chest_uid, character_name): when a
visitor opens a chest on someone else's plot they see their own private compartment of that chest, never the owner's items.
Nobody can ever see or take another player's stored items. The "storage" permission flag is removed. (Moving/removing the
chest object itself follows the move/remove permissions; removing a chest never deletes anyone's contents — each player's
compartment is kept and returned to that player's Collection Box / mailbox.)

---
# DESIGN v7.2 — personal storage pool, chests as access points (owner's direction; overrides v7.1 details)
Like Palia: each character has ONE personal storage pool (saved with the world, keyed by character name). Chests are only
**access points + capacity**. Opening ANY chest (yours or on a friend's plot) shows *your own* pool.
- **Capacity** (in stack slots) = sum of the capacity of the chests that character has placed on their own plot.
  Chest tiers: Small Chest 20 · Sturdy Chest 40 (copper) · Ironbound Chest 80 (iron) · Grand Chest 150 (gold) ·
  Starlight Chest 250 (starsteel). Placing more chests raises capacity.
- Removing a chest never moves or deletes items: they stay in the pool. If the pool is now over capacity you can still take
  items out but can't put new ones in until you're under. With zero chests placed you can't access storage until you place one.
- Visitors' chests on your plot don't add to YOUR capacity (only chests you placed count for you).

---
# DESIGN v7.3 — storage that suits collectors (owner's direction; refines v7.2)
Capacity is counted in **storage slots**, and **one slot holds up to 999 of a single item type** (the bag still stacks 99).
So capacity limits how many *different* things you hoard, not raw quantity.
- Chest slots: Small 40 · Sturdy 80 · Ironbound 150 · Grand 250 · Starlight 400 (sum of chests you placed on your plot).
  e.g. three Grand + one Starlight = 1,150 different item types × 999 each. Hoarding *everything* forever still hits a limit.
- **Collector displays** (placeable decor that ALSO stores its category without using main storage, and shows the items):
  Bug Terrarium (bugs), Aquarium (fish), Gem Cabinet (gems/ores), Curio Shelf (rare tree/forage finds). Tiered: each holds
  24 / 48 / 96 different types (1 shown per type, live/animated where possible). Great for screenshots/Photo Mode.
- **Collection Journal** (UI, J tab or own key): every fish, bug, gem, rare drop, crop, recipe discovered — with completion %,
  rarity stars, best sizes; milestones reward Hearth Tokens, titles and exclusive decor.
- **Rare drops** to collect: Mining gems by rock tier — garnet (t1), jade (t2), amethyst (t3), topaz (t4), sapphire & starheart (t5);
  Woodcutting finds — bird's nest, amber, golden acorn (oak), maple sugar crystal, heartwood knot (elder), star sap (starwood);
  plus existing rare fish/bugs. Low drop rates, boosted by skill level and tool tier; sell well or display.

---
# DESIGN v9 — Hearthlight Bundles (owner's direction; Stardew Community Center style, tied to the story)
- **Bundles** are sets of item slots (e.g. "Riverside Rarities": 4 rare fish; "Hearth Supper": 3 cooked dishes; "Woodland
  Timbers": oak/maple/elder logs + amber; seeds, crops, gems, bugs, rare finds...). Fill every slot → bundle complete →
  reward (blueprint/recipe/decor/tool upgrade materials/Hearth Tokens) and a story beat. Bundles live in "rooms" (groups) at
  the Great Hearth / library ("The Hearthlight Ledger"). Some slots accept "any N of these" choices.
- **Unlocking:** Bundle group 1 unlocks early in Chapter 1; groups 2, 3, 4, 5 unlock as the main story progresses (each
  chapter opens the next group). Completing groups is woven into chapter steps.
- **Co-op:** bundles are **shared per world** (a village-wide effort, like Stardew multiplayer); any player can donate; donations
  credited by name; host-authoritative, saved in world. A group unlocks when any player reaches the chapter.
- **Item badge:** any item that is still needed by an UNLOCKED, unfilled bundle slot shows a small **bundle badge** on its icon
  everywhere (hotbar, bag, storage, shop sell list, trade window, displays, item pickups). Selling such an item asks a soft
  "Needed for a bundle — sell anyway?" confirm. Once that slot is filled (or the bundle complete) the badge disappears for that
  item → safe to sell. Optional: badges for not-yet-unlocked bundles off by default (setting).
- Donating: walk up to the Ledger, open the bundle panel, drag/click items in (quality/size requirements allowed later).

---
# DESIGN v9.1 — SINGLE-PLAYER FIRST, co-op second (owner's direction; overrides v9 co-op rule)
All progression belongs to the **character**: main story, side quests, bundles, collection journal, skills, recipes,
unlocks, friendships. Nothing in your progression is filled, unlocked or skipped by another player. You can do quests and
bundles *alongside* friends (shared objectives like "catch X" count for each participant who does it), but each player
advances on their own. Bundles are per character (saved with the character; donations come only from your own items).
Village restorations caused by your progress are shown per player (driven by the LOCAL player's progress; client-side visuals/
colliders), so nobody is pulled ahead or left behind. Never design a system that requires another player.

# DESIGN v10 — Community Goals (shared, separate from personal progression)
A Community Board in the village shows rotating goals that EVERY player in the world contributes to (e.g. "Restock the
Festival Larder: 2,000 dishes", "Plant 500 saplings", "Catch 300 fish this week"). Progress bar, top contributors, and when a
goal completes *something happens* for everyone in that world: a festival, a new decoration in the plaza, a travelling
merchant visit, a permanent village upgrade, a cosmetic reward for all contributors. Never required for personal progression.
Host-authoritative per world now; designed so a future online backend could aggregate across all players (server-wide goals).

## DESIGN v11 — No sleeping (owner, 20 Dec 18:05)
- This is an MMO-style shared world: time is shared and nobody can skip it. **Sleeping is removed.** No "sleep until morning", no time skip, no sleep-gated saving or energy.
- **Beds are decor.** Interacting with a bed plays a lie-down pose (like sitting on a chair); press again or move to get up. Nothing else happens.
- Crops grow with shared world time only. Anything that previously happened "on sleep / next morning" (crop stage tick, forage respawn at 6:00, shop restock, daily caps) now ticks when the shared clock passes 6:00.
- Playtest pacing flag (hearthvale/playtest): no sleep shortcut; instead crops advance one stage every 5 real minutes while watered (first harvest in roughly 10 real minutes).

## DESIGN v12 — Instanced home plots (owner, 20 Dec 19:38; replaces the 4 plots on the shared map)
- Reason: with hundreds or thousands of players, plots on the shared land do not scale.
- The shared valley has NO claimable plots. Instead there is a **Home Gate** (an archway/path at the edge of the village). Walking through it takes you to **your own home plot**, a separate instance: your land, starter house, soil, decor, chests. Every character has exactly one; it is created the first time you go through. No claiming step.
- Inside every plot there is a **Visiting Board** (and the gate back to the valley). The board lists players currently on the server and your friends; pick one to travel to their plot (if they allow visitors). Per-visitor permissions (v7) apply on their plot exactly as before. Leaving returns you to the valley Home Gate.
- A friends list (add/remove by character name) is needed for the board; keep it simple for now.
- Implementation guidance: one plot scene (terrain patch with scenic backdrop, same 32 m build area and 2 m farm grid), keyed by owner. In single-player and host/join co-op the host simulates plot instances; only plots with players in them need to be loaded and synced, and players only see others in the same instance. Plot data stays per character (single-player first). Farming, housing, storage pool, permissions, chests and displays all move onto the instanced plot unchanged in rules. The old Layout plot coordinates are retired; quests that say "claim a plot" become "go through the Home Gate".

## DESIGN v13 — Enterable village buildings with real interiors (owner, 20 Dec 19:44)
Owner: "I'm looking for actual buildings that people can walk into... not just look at things and interact with a signpost."
The village's services move from outdoor stations/signposts into buildings the player walks into, each with a keeper NPC and interactable fixtures. Doors open as you approach; interiors are furnished, lit and cozy (same roof/wall fade or seamless walk-in as player houses; seamless preferred, no loading screen).
- **Blacksmith** — a forge in the middle of the room, anvil, bellows, quench trough, tool racks. The smith NPC: **repair tools** (tools now have durability that wears with use; a worn tool works slower/weaker, never breaks or is lost; repair costs coins + a little material) and **buy recipes/blueprints that unlock further tool tiers** (crafting the tier still needs the skill level and materials; the forge/anvil here is where bars are smelted and tools crafted).
- **General shop** — counters and shelves, shopkeeper NPC; seeds, soil, basics, sell goods.
- **Tavern** — the social heart. Villagers gather here in the evening per their schedules, sit, drink, chat and **play tabletop games with each other**; players can **join a table** (start with one or two simple original games: a dice game and a card-matching game), sit at the bar, talk to the **bartender**.
- **Kitchen / restaurant** (beside or attached to the tavern) — a big working kitchen and dining room; the **chef** NPC teaches/sells **cooking recipes** as Cooking level and friendship rise; the cooking stations here replace the outdoor cooking spot.
- **Premium shop** (later) — a boutique building for optional real-money purchases further down the line. For now: the building exists with a "Opening soon" sign and a display window; no purchases. When built it must be cosmetic-only (never pay-to-progress) and will go through Steam; nothing is implemented now.
- Also apply to the existing wardrobe/tailor (a proper shop with a working mirror) and, later, other services.
- All scale metrics from team/review/ENV_BRIEF.md apply (doors ≥ 2.3 m, real room heights). Outdoor signposts and floating text are removed (P18); each building has a hanging painted sign with an icon.
- Villager schedules, quests and tutorials are updated to point at the buildings and keepers.

## DESIGN v14 — Gathering and fishing feel (owner, 20 Dec 19:49)
- **Node health bar:** every gatherable node (tree, rock, ore, large forage) has health. Hitting it shows a small world-anchored bar over the node (fades after a few seconds of no hits). Damage per hit scales with tool tier vs node tier, so a better axe or pickaxe visibly removes bigger chunks; too-weak tools show a "needs a better tool" hint and a tiny chip. Co-op: one shared bar, host-authoritative.
- **Chopping:** each hit lands with weight (hit-stop, wood chips, leaf shake that settles quickly, a growing notch in the trunk); the final hit makes the tree creak, lean and fall away from the player with a thud, dust and bounce-free settle, leaving a stump and the log pile for the shared harvest window (v5). No rubbery wobble.
- **Mining:** cracks spread across the rock in stages with each hit, sparks and stone chips, the rock breaks apart into chunks on the last hit, ore glints revealed.
- **Fishing catch showcase:** on a successful catch there is no card. The character lifts the fish out, turns to face the camera and holds it up; the camera eases in; the real fish model is shown with its own effects (shimmer, glow, sparkle by rarity; size reflects the catch) with only a small name/size/rarity caption; then it tucks into the bag automatically. Skippable with a click after a moment; never blocks other players. First catch of a species and rare catches get a slightly longer flourish.
- **Fishing minigame:** may stay, but make it more tactile if possible (tension that responds to the fish's darting, visible fish silhouette and splashes in the water, rod bend and line tension matching the meter).
- **Bug catching and foraging** get the same care: sneak, swing with anticipation, a short show-the-catch beat for new species; picking plants bends and snaps them.
- All skill animations: anticipation → strike → impact → follow-through → settle, tools properly gripped, feet planted, no pogo.

## v15 (22 Dec 2026, owner)
- No child option for the playable character. Children appear only as NPC villagers.
- Child NPCs are non-romanceable — hard rule for any future romance/relationship system.

## v16 (23 Dec 2026, owner): world events are discovered, not announced
- No top-of-screen banners or HUD trackers for world events (Starfall Shower, wisps, merchant, etc.). Events spawn at random places and times and are found by exploring and by word of mouth.
- The world map (M) has a coordinate grid, with lettered columns and rows (e.g. "DJ") drawn over the map, and the player's current grid cell is shown. Players say "Starfall Shower in grid DJ" in chat and others flock there.
- Events can still be seen in the world itself (lights and sounds at a distance). Optional later: a "rumour" from villagers.

## v17 (23 Dec 2026, owner): no day counter; seasons and events follow the real-world calendar
- No "Day 1 / Day 2 / Day 300" counter anywhere: HUD, clock, journal, saves shown to players, chat or quests. The day/night cycle stays (time of day, sun, lighting, NPC daily routines), but days are never numbered or shown as progress.
- Goal: an MMO feel with no FOMO. Someone who joins a server "late" is never behind. No content, unlock, quest, shop stock or event depends on how many in-game days have passed.
- No in-game seasons. Seasonal looks and seasonal events (e.g. winter festival, spring blossom, harvest fair, Halloween) are tied to REAL-LIFE calendar dates (server or UTC date windows), so players know when to show up and everyone shares them.
- Recurring rhythms that need a cycle (shop rotation, NPC schedules, weekly community goals) use real-world day and week boundaries, or rolling timers, never an in-game day count.
- Random world events (SPEC v16) still spawn at random times and places, with no banner.

## v18 (23 Dec 2026, owner): character screen hub, saved outfits, professional UI
- One CHARACTER SCREEN (Tab), centred on a live preview of your character, shows everything about you: all skill levels with progress, equipped tools and accessories, the backpack/inventory, the current outfit, and currencies. K may still jump to the skills section, but skills are fully visible on the character screen.
- Outfits: you can't change individual clothing pieces on the fly. You build outfits at a WARDROBE (the housing wardrobe furniture and the tailor) and save them as named outfits (several slots). Saved outfits can then be switched freely from the character screen, anywhere.
- UI quality bar: nothing overlaps (text, hints, hotbar, panels) at any supported resolution (1280x720 to 3840x2160, 16:9 and 16:10, UI scale settings). Look professional, not generic or "AI-rounded": restrained corner radii, crisp borders, a consistent spacing grid, aligned baselines, and clear type hierarchy.

## v19 (23 Dec 2026, owner): top compass, rare nodes, tracking tonics
- COMPASS BAR at the very top centre of the HUD: shows heading (N/E/S/W and ticks) and icon markers for tracked things in range: the player's plot/home gate, the active quest target, a party member, and tracked rare nodes. Markers only appear within a limited radius, so the bar never clutters.
- RARE NODES, one family per gathering skill: woodcutting (rare tree), mining (rare ore/crystal vein), fishing (rare fishing spot/pool), bug catching (rare bug), hunting (rare creature). They are genuinely rare but never impossible: each family always has at least one live node somewhere on the map. When it's harvested, a respawn timer starts and it reappears at a different random valid spot. Nodes are shared in co-op/MMO with the shared harvest window (SPEC v5).
- TRACKING TONICS: craftable consumables, one per skill (e.g. Woodsense, Oreseeker, Anglers' Brew, Buzzseeker, Hunter's Draught). Drinking one shows that skill's rare nodes on the compass for 10–15 minutes, only within a limited range, so you still have to explore. A buff icon with a countdown shows the remaining time.
- Rare materials from these nodes feed bundles and rare crafts, so rare-node hunting is a meaningful loop.

## v20 (23 Dec 2026, owner): node distribution, smooth terrain, mounts later
- Higher-tier trees (and by extension higher-tier rocks/ore) are NOT clustered in one area. They are scattered across the whole map, rarer than low tiers. When more maps arrive, the top tiers mainly live on maps 2 and 3. Map 1 keeps a light sprinkle so progression never stalls.
- Terrain is smooth and easy to walk. No bumpy paths or noisy ground. Roughness and elevation only where it's intentional: cliff faces, rocky outcrops, riverbanks. Paths and the village surroundings are gently graded.
- Mounts are planned for later. Terrain, paths, slopes, steps (with ramps or slopes alongside) and navigation must allow smooth mounted travel: no jitter, no snag edges, gentle max slopes on main routes.

## v21 (23 Dec 2026, owner): natural left-click tool use, real hits, hunting leniency, loot rules
- **No "Press E" prompts for gathering.** Woodcutting, mining, bug catching and fishing don't show "Press E to …" interaction prompts. With a tool equipped on the hotbar, LEFT CLICK uses it, any time, anywhere: the axe always swings, the pick always strikes, the net always sweeps, and the rod casts.
- **Hits are physical.** Damage or a catch only counts when the tool actually connects: the axe head or pick tip meets the node's collider during the swing's contact window, or the net sweep volume contains the bug. Facing away or being out of reach means a miss, with whiff feedback (a whoosh, no impact VFX, no damage). Light aim assist is fine: a small turn-toward-target when the node is within a narrow cone and in reach, so it stays cozy, never auto-targets from far away.
- **Foraging pick-ups stay simple.** Walk up and pick (left click or the interact key), with no health bar.
- **Hunting (later) is lenient.** A shot that lands within a leniency zone around the animal (near miss) still makes that player a contributor. If anyone kills the animal, every contributor gets loot.
- **Loot is individual by default.** Every contributor in a node's shared harvest window (SPEC v5) gets their OWN independent loot roll. Non-party players never get copies of each other's drops.
- **Party loot is duplicated, not split.** In a party, whatever one member's roll yields, every party member present (within range or contributing) receives the identical items too, rare materials included. Nothing is ever halved.

## Backlog idea (23 Dec 2026, owner): ice-skating rink social hub, not scheduled yet
- An ice-skating rink as one of several social hubs. Players skate together (skate movement with glide, turns and simple tricks), sit around the rink, chat, and share drinks. A rink-side stall sells a special recipe or drink.
- Cozy lighting (lanterns, string lights, benches, fire pits), with music and ambience.
- Ties in naturally with the real-calendar winter season (SPEC v17), though the rink can be open all year.
- It's one of MANY social hubs. Plan the list later (tavern, rink, …).

## v22 (23 Dec 2026, owner): player profiles, bio, titles, flairs, photo galleries, inspect
- **Player profile:** each player has a profile made of character name, title, name flair, bio, skill levels, and a public gallery.
- **Bio:** free text the player writes to decorate their profile, kept to a short limit (e.g. 300 characters). It is moderated: block slurs and hate terms (with leetspeak, spacing and homoglyph normalisation), personal info (anything that looks like a real full name, phone number, email, street address or postcode, URL or social handle) and spam. Rejected text gets a gentle message. The same filter applies to character names, outfit names and gallery captions. Players can report profiles.
- **Titles and flairs:** unlockable titles shown with the name (e.g. "Ember Angler"), chosen in the profile. Name flairs are decorative frames, colours or icons on the nameplate, also unlockable. Both come from achievements, collections, events and bundles.
- **Photo mode → gallery:** every photo taken goes into your private gallery. You choose which ones to PUBLISH to your public gallery, which others can view. Unpublished photos stay private. You can delete any photo. There are caps: public gallery max 100, private gallery a generous cap (e.g. 300), with a clear "gallery full" message. Photos are stored compressed with thumbnails.
- **Inspect:** walk up to another player and inspect them to open a read-only profile view: their character screen (live preview, outfit, title and flair, skill levels), bio, and a Gallery button that opens their published photos. A Report button sits there too.
- **Privacy and safety:** nothing personal leaves the game automatically, and photos only become public when published. Moderation hooks are designed so a future server-side check can run on publish and bio updates.

## v19.1 (23 Dec 2026, owner): rare node population and pacing (supersedes v19's "at least 1")
- Per family, keep a LIVE POPULATION of rares: a target of 3 alive at all times on a map of map-1 size, scaled by map area and the server's player count, with a hard max per family (about 3 on map 1; more on bigger maps or busier servers). If 100 people are running around, there's always a rare out there to find.
- When one is harvested, a replacement spawns after a short delay (a few minutes, not 20–40), at a DIFFERENT valid spot that is:
  - at least a minimum distance from every other live rare of that family (e.g. ≥ 120 m on map 1)
  - not within the harvesting players' view or close range (e.g. ≥ 80 m from any player when it appears)
  - not at one of the family's last few spawn spots
  This stops "run 2 seconds and find another" and stops camping.
- Pacing target: it should feel like a real find. A focused player using a tracking tonic should find one roughly every 10–20 minutes of active searching. Without a tonic, rares are found occasionally while doing normal gathering. Soft pity: the longer a player goes actively gathering in that skill without a rare, the higher the chance a nearby rare spawns within their wider area (never in view). Nobody should go days without one. All of this is data-tunable, with telemetry counters (time between finds per player) to balance against.
- Rares are shared per SPEC v21: individual rolls, with party duplication.

## v23 (23 Dec 2026, owner): fishing rework: aimed casting into pools, plus finds
- Casting is aimed. Hold left mouse to show a landing indicator (an arc and a ring on the water) that moves further out the longer you hold, steered by where you face and aim. Release to cast. The bobber lands where the ring was, with no auto-snap.
- Fishing POOLS (bubbling spots) hold their own catch table: better fish, the rare pool for the rare family. The bobber must land INSIDE the pool's ring to fish that pool. Land just outside and you fish ordinary water.
- Pools can carry a small mini-game flavour per pool type: the bubble pattern hints at the fish (e.g. darting bubbles mean a quick fish), and the fight stays as it is.
- Finds: fishing can also turn up cozy, realistic oddities at low rates:
  - junk: worn boot, tangled line, driftwood, rusty can, recyclable for crafting
  - treasures: a small treasure chest with coins or a cosmetic
  - message in a bottle: a lore note, or a rare RECIPE (cooking or crafting) tied to fishing
  - lost items for villagers' small quests
  - seasonal finds tied to real-calendar seasons (SPEC v17)
  Keep the tables data-driven. The team designs the list.

## v24 (23 Dec 2026, owner): unlock codex, accomplishments, home showcases, free decor storage
- **UNLOCK CODEX:** a screen (a section of the character hub) listing EVERYTHING unlockable: titles, name flairs, outfits and clothing, decorations, wallpapers, floors, recipes, emotes, mounts later, and so on.
  - Locked entries show a lock icon. Hovering shows how to get it.
  - Unlocked entries drop the lock and can be clicked to equip or use, where that applies.
  - Filters by category, plus search.
- **ACCOMPLISHMENTS:** a full character progression page of long-term, account-style achievements.
  - **Firsts:** first tree, first node mined, first fish, first epic fish or bug, first rare resource, and so on.
  - **Tiered counts:** e.g. trees cut 100 / 1,000 / 5,000 / 10,000, and the same for ore, fish, bugs, crops, crafts, cooking and social goals.
  - **Rewards** along the way: skill-themed titles and flairs, home decorations, wallpapers and floors (e.g. a fishing wallpaper), and showcase furniture.
  - Progress bars, recent unlocks, and per-skill sections. Rewards feed the codex.
- **HOME SHOWCASES** (inspired by museum-style collections, but personal and in the player's home):
  - AQUARIUM: a placeable aquarium for your plot or house. You place fish you've caught into it and they swim inside. Sizes range from a small tank to a large walk-through display.
  - INSECTARIUM / bug house: a placeable display or walk-through for caught bugs.
  - Both are movable like any furniture, earned through accomplishments or crafted. They show the species' name plaques.
- **STARTER HOME:** a very basic home, but EVERY prop (bed, chests, drawers, table, rug, lamps…) is an individual placed item. It can be moved, rotated, or picked up into storage.
- **DECOR STORAGE:** decorations, furniture, wallpapers and floors do NOT use inventory or chest capacity. They live in a separate, unlimited Decor Storage, reachable in build mode and from any home chest. Collect freely.

## v25 (23 Dec 2026, owner): masculine and feminine bodies, gender-fitted outfits, pets, outfit auras and idles
- **Body types:** the creator offers a clear masculine body and a clear feminine body, each in several builds (slim / sturdy / elder; child for NPCs only). The masculine body has a flat chest, broader shoulders, narrower hips and a masculine stance and walk tuning. Today every build reads feminine (breast shape), which is wrong. Faces, hair and all customisation work on both.
- **Every outfit has a proper variant for each body type.** A dress-style outfit (e.g. a witch outfit) has a designed masculine counterpart (robe, coat, tunic cut) that keeps the outfit's theme, colours and motifs. It must never be the feminine garment stretched onto a masculine body. The same applies to cosmetics from shops, events and future mystery/premium skins: you always receive the version that fits your character's body type. No one should feel an outfit "belongs to the other gender". The fit test covers every outfit on every body type and build.
- **Pets:** cosmetic companions that follow you (cat, dog, fox, bunny, a butterfly or fluttering sprite, a small owl…). They don't affect gameplay. They have idle and follow behaviour, sit when you sit, and are visible to others. Summon and dismiss them from the character hub; they're unlocked via the codex.
- **Outfit auras and special idles:** special outfits can carry a tasteful effect: soft sparkle, petals, gentle glow motes, frost glints, fireflies. Cozy and elegant, never a loud cartoon-game aura. Rules:
  - capped intensity and particle count
  - fades with distance, so far players aren't a light show
  - respects a "reduce effects" setting
  - lighting that sells the materials: proper sheen, glints and subsurface
  - the effect only, not loud
  Special outfits can also have a unique idle animation that plays when the full outfit is worn.
- All of this is original Hearthvale design. Other games are reference for quality only, never copied.

## v26 (23 Dec 2026, owner): top-tier rendering and lighting
- The owner wants the game to look "tip-top": Disney-styled and cozy, but with a fully polished modern lighting and shading stack. He listed rendering terms to inspire it: ambient occlusion, caustics, chiaroscuro, global illumination, luminance, path tracing, penumbra, refraction, specular, subsurface scattering, umbra, volumetrics, denoising, occlusion culling, spectral shading.
- Approach (Godot 4.5 Forward+):
  - real-time GI (SDFGI/VoxelGI, or baked LightmapGI for static village interiors)
  - SSAO + SSIL
  - soft shadows with proper penumbra
  - contact shadows
  - volumetric fog and light shafts
  - SSR and refraction on water, with caustics in the shallows
  - skin and leaf subsurface scattering
  - physically based specular and sheen on cloth and hair
  - bloom and glow
  - a filmic tonemapper with a colour-grading LUT per time of day
  - chiaroscuro-style warm/cool contrast for coziness
  - TAA/FSR2 with sharpening
  - occlusion culling
- True path tracing isn't available in Godot's real-time renderer. We get its look from GI, baked lighting and screen-space effects.
- Hard constraints:
  - Stays inside the performance budget: 60 fps at 1440p on an RTX 3060 Ti-class GPU at "High".
  - Graphics quality presets (Low / Medium / High / Ultra) in Settings.
  - Every effect can be scaled or disabled.
  - The Art Director signs off every look change.

## v27 (23 Dec 2026, owner): no cheating, no duplication
- The game must be exploit-free: no item or currency duplication, no inventory, chest or bank desync between players, no trading or Trading Post exploits, no client-side editing of items, skills or currency, no speed or teleport hacks, and no harvesting nodes from outside range or faster than allowed.
- **Server-authoritative design.** Every economy-affecting action (inventory moves, crafting, trading, shop buy/sell, Help Board requests, booths, bundles, Community Goals, chest and storage-pool transfers, harvest and loot grants, decor storage, gifting, mail later) is a REQUEST to the authority (host now, dedicated server later). The authority validates it and applies it atomically, with unique transaction ids for idempotency, so a duplicated or replayed packet can never grant twice. Clients only display the result.
- **Validation:** range and line-of-sight checks, cooldowns and rates, tool tier, ownership and permissions (plot perms), inventory capacity, and sane movement speed. Reject and log anything that fails. No client RPC may set state directly.
- **Persistence:** saves are written atomically (temp file + rename), and multi-party transfers either commit fully or not at all, so a crash or disconnect mid-trade can't dupe or delete.
- **Honest limit:** in today's host/join co-op, the HOST's own machine could be modified. Full protection needs a dedicated server, which the code must be ready to move to (the same request/validate APIs). Never trust client saves for shared-world economy data.
- **Tests:** an automated exploit suite covering replayed and duplicated requests, simultaneous chest access by two players, disconnect mid-trade, a full inventory during a trade, negative or overflow quantities, out-of-range harvests, rapid clicks, and save/kill/reload races.

## v28 (23 Dec 2026, owner): mounts (design now, build after animation polish)
- Mounts must be GROUNDED and fit a cozy storybook valley. Nothing flying and nothing mechanical or modern (no cars). They move believably: weight, gait cycles, footfall and turning. They scale with the world.
- The studio chooses the mount roster itself; the owner deliberately gave no list. Pitch concepts with pictures and motion tests, and get AD and producer sign-off, before the owner sees them.
- **World scale must make mounts meaningful.** Crossing the map on foot should feel like a journey, and noticeably quicker mounted. In the village, a mount must not feel absurdly fast next to buildings and people. That means a slower village gait, or a larger village with wider streets. Set target travel times: e.g. 3–4 minutes edge to edge on foot on map 1, about half that mounted, and 30–45 s to cross the village on foot.
- **Build order:** mounts are implemented only AFTER core character animation is polished (locomotion, idles, gathering, interactions, villager animations). Concept, design and scale work can happen now.
- **(v28 addendum, owner):** a BASE MOUNT is earned through normal play by everyone, never paid for. Unlocking it must feel meaningful: not on day one, but a real earned milestone (e.g. a multi-step questline that ties into skills and the village), and you clearly feel the difference once you have it. Other mounts are also unlockable through play (accomplishments, bundles, real-calendar events). Paid content, if any, is COSMETIC ONLY: mount skins, tack and saddles, never speed or access.
- **(v28 addendum 2, owner):**
  - **Single-rider mounts are the main focus.** Ship several single-rider mounts first.
  - **Then ONE special co-op mount for 2 riders,** a driver and a passenger in your party. It must feel co-op and special. Riders must fit and not clip, mounting and dismounting work smoothly, and the passenger moves with the mount with no rubber-banding or jitter: the passenger is parented to the mount and network-smoothed. Larger party mounts (up to 4) are a possible later step.
  - **Base mount unlock: APPROVED direction.** A questline across several skills and villagers ending in a small ceremony at the stables. It then leads into raising future foals through care, never through a day count (SPEC v17).
  - **Stables:** collected mounts live in your stables. You can feed, groom, pet and keep them happy. Happy, well-fed mounts can occasionally produce small gifts to collect (e.g. shed hair → yarn, a found trinket).
  - **NO LOSS, ever.** Mounts never run away, die, get sick or get taken away, and nothing decays into a penalty. Neglect or being offline for any length of time only pauses the bonuses: happiness rests at a neutral floor, and uncollected gifts simply wait. Players keep every mount forever.

## v29 (23 Dec 2026, owner): glider
- **Earned glider.** It's unlocked through its own questline, never paid for. It is NOT flight: from height (cliffs, hills, towers, ledges), jump, then jump again in the air to deploy, and glide down with gentle descent and steering. Proper deploy, glide, steer and land animations; land and stow on touchdown. Works with smooth terrain and the mount-ready world (v20).
- **Glider types and customisation.** Several earnable natural gliders (e.g. leaf canopy, patchwork kite cloth, a feather-and-wicker frame), unlocked via quests, accomplishments, bundles and events, with colour and pattern options. Default gliders must still look lovely, crafted and appealing, not plain.
- **Outfit-tied glider skins.** Special outfits can carry a unique glide form usable only while that outfit is worn. For example, a winged outfit sprouts wings on the double jump and glides with them. These are clearly more special: unique silhouette, motion and subtle aura (v25 rules: tasteful, distance-faded).
- **Tiering rule (gliders, mounts, outfits).** Unique and special skins must look clearly distinct and more special than defaults (silhouette, animation, effects, materials), while defaults stay attractive enough that people enjoy them. Paid items, if any, are cosmetic only (v28).
- **Build order.** Like mounts: design now, build after core animation polish.

## v30 (23 Dec 2026, owner): emote wheel, emotes and quick-emote stickers
- **Emote wheel.** Hold T to open a radial wheel of your unlocked emotes, release on one to play it. You can have several wheels (1, 2, 3…); while T is held, the mouse wheel cycles between them. Wheels are configured on the character screen by dragging unlocked emotes into wheel slots (e.g. 8 per wheel). Keybind is rebindable.
- **Emotes (animations).** Personality poses and actions:
  - sit on the ground, point, laugh, clap, wave
  - peace sign / finger-out silly pose, heart hands
  - cute poses, serious and cool poses
  - shrug, cheer, bow, dance, think, sleepy yawn
  Each works on every body type (v25), loops or one-shots as appropriate, blends cleanly in and out, cancels on movement, and is visible in co-op.
- **Quick emotes (stickers).** Small animated stickers that pop above your head without a body animation: a heart, a waving hand, "come here", "!" / "?", a sparkle, a laugh, a thumbs-up, "follow me", "thank you". Cozy and fitting the game's style. They're on their own section of the wheel (or a second hold key) and visible to nearby players. Rate-limited, with no spam.
- **Unlocks.** A starter set by default. More via accomplishments, events, bundles and the codex (v24). Paid, if ever, is cosmetic only.

## v31 (23 Dec 2026, owner decisions)
- **Map 1 grows to about 800 × 800 m**, following team/design/MOUNTS_SCALE.md:
  - WORLD_HALF goes from 200 to 420, the edge walls to 400, and the terrain extent to 440.
  - Biome centres sit about 2.1× further out and biome radii are about 1.5× larger.
  - The village measures about 190–210 m from gate to gate, with streets 12 m wide and roads 4.8 m wide. A 35 × 25 m stables pad is reserved.
  - The new ground gets 10–12 new points of interest.
  - The map grid (v16) scales its cells to the new size.
- **Sprint eases back to a jog** after a long continuous sprint. There is no visible stamina bar. The ease is gentle, and stopping or walking briefly restores full sprint. Mounts keep their value.
- **Rare spots: always keep 3 live per family** on map 1, scaling up on busy servers. Pacing rule from the owner: a focused player who drinks a 15-minute tracking tonic must find AT LEAST 2 rares in that window. Tonic duration is 15 min. Tune tonic range, spawn spacing and respawn delay with the simulator until that holds on the 800 m map: p10 ≥ 2 finds per tonic for a solo player, and still ≥ 2 on a busy server.

## v32 (23 Dec 2026, owner): vertical world for gliding and climbing
- The 800 m map is built with verticality in mind for the glider (v29) and CLIMBING:
  - real hills and ridges
  - cliffs and bluffs to climb and glide from
  - towers
  - a waterfall with a reachable top
  - high bridges
  - lookout and scenic spots with views over the village and valley (e.g. a bridge overlook, the waterfall top, a hilltop folly, a cliffside bench)
- **Smooth where you walk, dramatic where it's meant to be.** v20 still holds for paths and open walkable ground (gentle, mount-ready). Height comes from deliberate cliffs, ridges and landmarks, never from bumpy noise.
- **Glide routes:** several launch perches of 20–40 m with long, readable glide lines to landing areas. A glide from a high point should reach a meaningful distance (glide ratio about 4:1, per GLIDER_PITCH.md).
- **Climbing (new mechanic):** players can climb most rock faces, cliffs and suitable walls, with a climbing stamina bar, in the style of classic open-world adventure games. The bar is visible only while climbing (or gliding, if gliding uses stamina), drains as you climb, and refills on solid ground. When it runs out you slide or drop. It must stay cozy: generous stamina, ledges to rest on, and no fall damage beyond a soft stumble. Some surfaces are not climbable (smooth walls, buildings by default), marked clearly by material. Sprint still has NO stamina bar (v31).
- **Build order:** world layout (cliffs, towers, lookouts, perches) is designed into the 800 m resize now. Climbing and gliding mechanics and animations come with the mount/glider phase, after animation polish.

## v33 (23 Dec 2026, owner): an exploration world, not biome zones. This REPLACES the zoned layout in world_800m_layout_sketch.png
The owner rejected the single forest, quarry, meadow and lake zones. Gathering must make players roam the whole map, never queue in one congested area. "I'm going mining" should mean running around the world finding nodes, not "I'm going to the quarry".
- **No resource zones.** Remove the FOREST / QUARRY / MEADOW / LAKE disc layout. Landscape character can still vary gently across the map, e.g. a damper lowland, a rockier highland, sunnier slopes, so it feels like real geography, but every resource is spread across the whole map.
- **Trees everywhere.** Choppable trees are dotted across the whole map in natural groves, copses, lone trees and along paths and streams. Plenty of non-choppable "world" trees, such as hero, landmark and dressing trees, stay mixed in and are clearly distinct.
- **Rocks where rock belongs.** Mining nodes sit where they look natural: at the foot of and along cliff faces and bluffs, on rocky outcrops, in boulder fields, on riverbanks and gorge sides, and near the waterfall. Never randomly in open meadow. Higher-tier ore favours harder-to-reach spots: cliff ledges, gorge walls, high ground (ties into climbing, v32).
- **Meadows and forage dotted around.** Flower meadows, forage and bug spots are small patches throughout, not one meadow biome.
- **Water spread out.** Streams, ponds and the river run through the map, with fishing spots along them. The lake can stay as one water body, but it is not a zone.
- **Tiers spread (v20 still holds):** low tiers are common everywhere, higher tiers are rarer and further from the village. Rares (v19/v31) use the same natural-placement rules.
- **No hotspots.** Spawn density is evened out so no single area carries most of the nodes of a type, e.g. no 100 m cell holds more than about 15% of a resource's nodes. Respawns and relocations prefer other parts of the map.
- Content's rare-spawn and tonic sim re-runs on the real placement.
- World redoes the 800 m layout sketch on these rules before building. It keeps the v32 verticality (cliffs, perches, lookouts, waterfall, bridge) and the village at the centre, and shows node-distribution heatmaps per resource. The AD and the owner review it first.

## v34 (23 Dec 2026, owner P83): Home Gate must never catch you by accident
The owner reports that running through the village entrance archway instantly teleports you home, so you have to run AROUND the arch to get into the village. Producer decision, combining the team's options:
1. **No walk-through trigger, ever.** Going home is always a deliberate interaction. Remove the trigger volume from the archway.
2. **The archway is just an archway.** Walking through it enters or leaves the village normally.
3. **The Home Gate is its own structure beside the road, not in the path:** a little garden gate in a hedge, with a lantern and a "Home" sign, a few metres off the main road just outside the arch. Walking up shows "E  Go home". Pressing E plays a short gate-open transition, then the plot loads. Walking past does nothing.
4. **Extra ways home**, so you never have to trek back:
   - a "Go home" button on the M map and in the pause menu (with a 1.5 s channel and a cozy swirl; cancels if you move)
   - "Return to village" from your plot via the matching gate on the plot
   Both are server-validated (no use mid-trade or mid-event).
5. The quest text, the map marker (grid cell), render_occluders and the tutorial point at the new gate. Old saves are unaffected.
Acceptance: an integration test runs the player straight through the arch both ways 10 times and asserts no teleport. E at the gate goes home, and the map/pause "Go home" works and cancels on move.

## v35 (23 Dec 2026, owner P84): the next build is gated on a polished, complete map 1 and village
The next build (v0.3) does not ship until the village centre and map 1 pass a polish gate:
1. **The village square is redesigned as a composed space**, not a pile of props:
   - a clear central plaza around the fountain with open walking lines to every shop door
   - landmarks (fountain, Help Board, notice board, well, hearth flame, Ledger) each in their own considered spot, with breathing room and a purpose
   - benches in sociable groupings facing each other or a view, never stacked rows
   - planting framing the edges, never intersecting props
   - lanterns and lighting composed for dusk and night
2. **Zero intersections and zero floating** anywhere in the village (QA sweep: floating, overlap, reachability all at 0 for the village).
3. **Lively:** villagers grounded and doing real things at real stations (P54, P58, P61); ambient life (birds, butterflies at real scale, smoke from chimneys, wind in trees, water sounds at sane volume).
4. **Every owner item P49–P84 closed or explicitly deferred** with the owner told.
5. **Map 1 built to SPEC v33** (exploration layout, cliffs v3, natural node placement), with the v32 verticality kept.
6. **A first-time-player walkthrough** by a reviewer who hasn't worked on it: a Forward+ video or frame sequence from spawn through the village at day, dusk and night. The AD signs off.

## v36 (23 Dec 2026, owner): climb (almost) anything. This supersedes v32's "only natural rock is climbable"
- **Freedom to climb anywhere:** every hill, mountain, slope, cliff, rock, boulder, wall and building exterior, fence and large tree trunk can be climbed. "Can I get up there?" is always answered by "yes, if you have the stamina". This works in the style of open-world climbing: stamina is the only gate.
- **Short exclusion list:** water and waterfalls, moving objects (NPCs, players, mounts, carts), other players' home plots where you lack the visitor permission, interior ceilings, and the outer map edge walls (soft-blocked with a gentle "the mountains are too high here" at the boundary).
- **Surfaces change cost, not permission:** rough rock and wood cost normal stamina. Smooth or wet stone and waterfall-polished faces cost about 2× stamina and slow you (you can still climb them). Rain makes everything slightly slippery (×1.25 cost, a cozy "slippery!" bark), never blocked.
- **Consequences for World and Props:** the climbable flag becomes the default-on physics layer for all static geometry; only exclusions opt out. The cliff kit's "smooth non-climbable" variant becomes "slippery: costs more". Routes, perches, resting ledges and the walk-up paths from v32 still matter: climbing everywhere must stay cozy (generous stamina, ledges on tall faces, no fall damage).
- **Security:** the authority server validates climb speed and stamina (v27), and there's no climbing into closed interiors or through ceilings.
- Climbing still ships with the mount/glider phase; the world is built for it now.

## v36.1 (23 Dec 2026, owner clarification): climb the LANDSCAPE, not built or living things
- **Climbable:** natural landscape that a player would expect to climb in a game. That means cliffs and bluffs, rock faces, rock shelves and terraces ("the next level up"), outcrops, boulders, mountain and hill slopes too steep to walk, gorge walls, and the land around waterfalls (not the water).
- **NOT climbable:** buildings, walls, fences, roofs, trees and trunks, props and furniture, bridges and piers, water and waterfalls, moving things, plots, and the map-edge walls. Grabbing these plays the soft "can't get a grip" slip.
- Climbable stays the default for terrain and rock geometry only (the terrain steep-slope flag plus the rock and cliff kits). Everything else is opt-out by category.
- Smooth or wet rock still costs more stamina rather than blocking; rain makes rock slippery.
- This supersedes the v36 list wherever the two conflict.
