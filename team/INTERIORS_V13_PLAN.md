# Village Interiors plan (DESIGN v13) — Village Interiors lead, 20 Dec

Owner: "actual buildings that people can walk into... interact with everything, not just a signpost."

## 1. Technical approach
- **Seamless walk-in, no loading screen.** Each service building is a `VillageBuilding` (new `src/interiors/`) assembled from the
  Housing room kit (`HouseRoom` + `HouseKit` pieces): real walls with colliders, 0.2 m floor, plank ceiling, roof, round-top door
  that swings open as you approach. Kit metrics already meet the scale rules: door clear 1.28 m wide x 3.1 m high, ceiling 3.35 m,
  walls 3.6 m, ridge 6.9 m (5x5) / 8.6 m (10x10). Player is 1.86 m.
- **Camera:** same cut-away as player houses (`house.gdshader` dither fade): roof off and camera-side walls fade above the stone base
  while the local player is inside; `PlayerCamera.set_interior()` pulls the zoom in and ignores the shell colliders. Audio goes
  indoor (`Audio.set_indoors`). Inside test is done in the building's local frame, so buildings can face the plaza at any angle.
- **Placement:** `VillageInteriors.SITES` (role -> ring angle/radius, rooms, fixtures). `WorldVillage._ring()` builds these instead
  of the old closed shells for the roles it covers, so they are part of the World tree (colliders, markers, footsteps).
- **Markers move indoors, names stay.** `market_stall`/`shop`, `wardrobe`, `workbench`, `cooking_station`, `smithy_anvil`,
  `smithy_forge`, `tavern_bar`, `tavern_hearth` now point at spots inside. Existing schedules and quests keep working and the
  keepers stand at their counters. New: `tavern_seat_1..8`, `tavern_dice_1..3`, `tavern_stage`, `kitchen_range`, `kitchen_pass`,
  `smithy_counter`, `store_counter`, `tailor_mirror`, `boutique_door`.
- **NPCs walk through the door:** `NpcPlaces.route()` gets a portal hook: a route that starts or ends inside a building goes
  via its door (outside point, threshold, inside point) instead of a straight line through the wall.
- **Fixtures** are new Blender-built GLBs (`tools/interiors/build_fixtures.py`, same `hkit` conventions and `hs_*` materials, so
  the texture library binds in Godot) in `assets/custom/interiors/`. Interactables are `GameplayStation`-style nodes (prompt only
  when near; no floating text).
- **Lighting:** warm omni lights per room (always on indoors, brighter at night), forge/hearth flicker lights, hanging lanterns.

## 2. Floor plans (grid unit 1.5 m; sizes are outer; front wall faces the plaza)
| building | rooms | fixtures / interaction points | keeper |
|---|---|---|---|
| **Ironbell Smithy** (ring 196 deg) | forge room 7.5 x 7.5 m + side store 4.5 x 4.5 m (arch) | **Forge** in the centre (stone hearth, hood to the ceiling, fire glow, embers, smoke): smelt bars. **Anvil** on a stump: craft tools. Bellows, quench trough (steam), **smith's counter**: repairs + tool manuals. Store: **workbench** (general crafting), tool racks, coal bin, ore crates | Brann at the anvil 7:00-12:00, 13:30-16:00; forge 6:00, 17:30 (existing schedule) |
| **The Snug Lantern** tavern (ring 140 deg) | hall 15 x 15 m | **Bar** with back-bar shelves and casks (talk to Marigold), hearth with armchairs, 4 trestle tables with benches, **dice table** (join a game), stage corner (lute, stool, rug), wagon-wheel lantern chandeliers | Marigold behind the bar 11:00-15:00 and 18:00-1:00 |
| **Lantern Kitchen** restaurant (attached, east of the hall) | dining room 7.5 x 7.5 m (open archway to the street, arch to the hall) + kitchen 7.5 x 7.5 m behind it (arch to dining) | Dining: 3 laid tables, sideboard. Kitchen: **2 ranges** (cook), prep tables, pantry shelves, hanging pot rack, sink, **chef's pass** (buy recipes) | Chef (new villager, ask to Narrative; until then Marigold covers the pass) |
| **Pennywhistle Provisions** (ring 246 deg) | shop 7.5 x 7.5 m | L-shaped **counter** (buy / sell), seed racks, goods shelves, sacks, barrels, scales | Fennick 6:30-12:00, 13:00-17:00 |
| **Thimble & Thread** tailor (ring 30 deg) | shop 7.5 x 7.5 m | **Mirror** (wardrobe; live reflection of the player), mannequins, fabric bolts, sewing table, changing screen | Posy 8:45-12:30, 13:30-16:30 |
| **Premium boutique** (ring 272 deg, the free cottage) | shell 4.5 x 4.5 m, door locked | display window, hanging "Opening soon" sign. No purchases, nothing implemented | none |

## 3. New mechanics
- **Tool durability** (`ToolWear`): every tool has wear points (120 / 200 / 320 / 480 / 700 uses by tier). Uses add wear. Condition
  100-50 % = full strength; below 50 % "worn" (x0.85 gathering power), below 20 % "badly worn" (x0.7), 0 % "blunt" (x0.55). Tools
  never break or vanish. Saved per tool id in the character profile (`profile.tool_wear`). A bar on the tool's icon (hotbar, bag)
  shows condition once it is below 100 %.
- **Repair** at the smith: coins scale with missing condition and tier (full repair 20 / 45 / 90 / 180 / 360) plus one material
  (stone / copper / iron / gold / starsteel bar) when the tool is below 50 %. "Repair all" button.
- **Tool manuals** (smith): Copper 300, Iron 900, Gold 2400, Starsteel 6000 coins, bought in order. A tier's tool recipes need its
  manual as well as the skill level and materials. Bars are smelted at the Forge, tools made at the Anvil (new recipe stations).
- **Chef recipes**: Berry Pie, Veggie Stew, Pumpkin Soup (and new dishes later) are taught at the chef's pass for coins, gated by
  Cooking level and friendship with the chef. Starter recipes and quest recipes are unchanged.
- **Tavern dice game "Lantern Dice"** (original push-your-luck game): roll two dice and add them to your turn pot; a single 1
  ("a gust") loses the pot, double 1 ("lights out") loses your banked score; bank whenever you like; first to 50 wins. Villagers
  seated at the dice table play each other in the evening (dice roll on the table, bubbles); the player sits on the free bench to
  join against whoever is there. Winning gives friendship with the table once a day; no coin stakes. Card matching comes second.
- **Co-op:** shops, repair, recipes, cooking and the dice game act on the local player's own inventory/profile, like the existing
  stations (inventories are client-owned). Keepers are replicated villagers. Doors and cut-away are local visuals.

## 4. Order of delivery
1 Smithy + tool wear/repair/manuals. 2 Tavern + kitchen + chef recipes + dice game. 3 General store (buy/sell moves in).
4 Tailor with mirror + boutique shell. 5 Remove the outdoor stall, booth, workbench, stove and their signposts; hanging icon signs.
Each stage: parse check, headless test (`tests/interiors_logic_test.tscn`), Forward+ shot with the player in frame
(`team/review/interiors_*.png`) to the Art Director.

## 5. Asks (posted in the inboxes)
Lookdev: bespoke shells later (same footprints, real door openings). World: site angles, flat pads, plaza lanes. Gameplay/Systems:
wear hooks for farm tools, rod and net. NPC: portal routing, service options in talk. Narrative/Quests: chef villager, evening
tavern entries, text that says stall/booth. UI: review the repair / manuals / dice panels. Art: props and icons. Audio: forge,
tavern murmur, dice.
