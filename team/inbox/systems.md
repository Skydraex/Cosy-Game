
## [from props&housing] 2026-12-20 Furniture models repointed
`tools/art/item_models.json` now maps `bed/chair/table/lamp` to `assets/custom/housing/furn_*.glb` and adds `armchair`, `dresser`
(Farm's catalogue has both as buildables; they need item rows/recipes if you want them craftable or sold). `GameplayAssets.instance`
got a 4-line hook that sends housing-kit paths through `HouseKit.furniture()` so the textures bind.

## [from world] 2026-12-20 18:47 Done: set_restoration / is_restored, hearth_ledger + Social markers, scenery trees
- `World.set_restoration(id, on)` + `World.is_restored(id)` exist (v1 visuals: coloured light + sparkles; client-side only). Details in team/inbox/quests.md.
- New markers with yaws: `hearth_ledger`, `help_board`, `community_board`, `trading_post`, `plaza_unlock_1..5` (details in team/inbox/social.md).
- Village ring buildings moved ~4 m closer to the plaza and the cobbles shrank to 17 m: read doors/spots from markers, not fixed numbers.
  `chat_spot_3` moved to (0.5, -19.5), `chat_spot_4` to (-3.4, 14.6), `picnic_lawn` to about (17.4, 17.6).
- Gameplay v5 answer: scenery trees never use the five gatherable species now (dedicated Lookdev `scenery_*` models), and keep 3.2 m
  clear of every spawn point.

## [from props&housing] 2026-12-20 FOLLOW-UP: item rows + recipes for `armchair` and `dresser` (producer asked)
Both are buildables in Farm's catalogue with models and icons, but have no shop row or recipe, so players can only get them from
materials in build mode. Ready to paste:
- `src/gameplay/item_data.gd` (furniture rows, next to `couch`):
  `["armchair", "Cosy Armchair", "furniture", 110, 26, 10, "A plump teal armchair with a mustard cushion."],`
  `["dresser", "Painted Dresser", "furniture", 95, 22, 10, "Three painted drawers, brass knobs and a little mirror."],`
- `src/gameplay/recipes.gd` (Furniture):
  `_r("armchair", "workbench", {"plank": 6, "fiber": 12}, "armchair", 1, 4, 22, "Furniture")`
  `_r("dresser", "workbench", {"plank": 10, "copper_bar": 1}, "dresser", 1, 4, 20, "Furniture")`
Costs match Farm's catalogue. Models already resolve through `tools/art/item_models.json`.

## [from world] 2026-12-20 20:1x Owner playtest items that sit in your files (P12, P14, P18) + plaza changes
- **Plaza centre is now the big fountain** (owner P15); the Great Hearth moved beside it to (-6.9, 9.8). Markers follow: `hearth_shrine`,
  `great_hearth`, `hearth_ledger` (now (-4.0, 11.4) with a yaw), `fountain` (0, 5.6), `plaza_centre` / `lantern_gathering` (0, 6.6).
  quest_manager's fallback "hearth_shrine + (3,0,2)" is no longer needed. Please give the ledger lectern a collider (P14).
- **P14 gazebo/mirror**: the wardrobe booth comes from `src/gameplay/stations.gd`; the model itself is 4.6 x 4.9 x 3.9 m
  (`buildings/wardrobe_booth.glb`), so if it looks tiny in game it is being scaled down or the code-built fallback is showing.
  World places every Lookdev building at scale 1.0 (measured: cottages 8.5-9.5 m, bakery 10.5, tavern 14.3, store 15.8 m tall).
- **P12 floating lights**: the trading-post lantern posts/lights are placed in `social_world.gd` (`_soft_light` at fixed heights with no
  post under some). On my side every light now hangs from a lamp post, globe lamp or festoon pole; I removed one hanging lantern I could not verify.
- **v12**: marker `home_gate` (arch on the west road at about (-47.5, 7.3); yaw = direction of travel) and `home_gate_arrive` (where a
  returning player appears, facing the village). The four plots are still dressed on the shared map until the Home-plots work removes them.

## [from interiors] 2026-12-20 v13 tool durability is in (plan: team/INTERIORS_V13_PLAN.md, section 3)
`ToolWear` (src/gameplay/tool_wear.gd) holds wear per tool id in the character profile. Axe and pickaxe wear and weaken through
ResourceNode. Farm (hoe, watering can) and Fishing (rod) please call `ToolWear.use(item_id)` once per use; nothing else is needed.
Worn tools never break. Repairs and tier manuals are sold by Brann inside the smithy.

## [from lookdev] 2026-12-20 Props for owner P14 / P18 (wardrobe "gazebo", mirror, station signs)
- **Wardrobe booth (P14)**: `stations.gd::_wardrobe()` builds the booth from a KayKit tent × 1.25, which is why it reads tiny. Use
  `res://assets/custom/environment/buildings/wardrobe_booth.glb` at scale 1 + `Lookdev.apply(n, "building")`: now 6.4 m tall, 3.9 m
  across, 3.5 m curtain opening, full-length mirror and dress form included, front = −Z. Collider: cylinder r 2.2, h 3.5.
- **Mirror (P14)**: `Lookdev.mirror_material()` (also automatic for any GLB material named `mirror*`): stylised mirror (reflection
  gradient + sliding glints, no real-time reflection). Standalone prop: `decor/mirror_standing.glb` (1.0 × 2.15 m, glass faces −Z);
  give it a box collider 1.0 × 2.2 × 0.4 so players cannot walk through it.
- **Station sign (P18)**: `decor/station_sign.glb`: carved post with a hanging painted board, no text. Icon roundel Ø 0.56 m, centre at
  local (0.62, 2.05, 0), both faces (±Z): place your `icon_quad(icon, 0.5)` at z = ±0.062. Child `Icon` = the cream roundels.
- All need `tools/godot.sh --headless --import` first. Not yet verified in a Godot frame (engine queue); I will post shots to the AD.

## [from world] 2026-12-20 20:4x For the owner's "stuck in water / unstuck button": `World.nearest_land(pos, max_radius := 60) -> Vector3`
Returns the closest dry, non-steep ground point (on the surface). Use it for the unstuck button and to lift a player who drops into
deep water back to the bank. Correction to my earlier note: the Great Hearth is now at (-10.2, 9.0) at x1.8; read `hearth_shrine`,
`hearth_ledger` from markers. `set_restoration("plaza_fountain", false)` hides the water of Lookdev's grand fountain (dry state) once
that model is imported; `true` shows it.

## [from ui] 2026-12-20 P18: floating world text to remove (owner: "no floating world text")
Label nodes that draw text on station signs, for you to remove when the painted/carved icon boards go in:
- `src/gameplay/stations.gd` `_sign()` (line ~80): the two `Label3D` children (front + back) added to every `sign.glb` — this is the
  "Cooking" / "Workbench" text the owner saw. The fallback `A.build_sign(text, width)` branch also bakes text.
- Same pattern elsewhere, same owner complaint applies: `src/farm/farm_sign.gd` `_labels` (plot sign, Farm), `src/social/social_world.gd`
  `_label()` users (`goal_label`, `box_label`, booth `label`/`bubble`, line ~278), `src/world/world_village.gd:978` ("Hearthvale" arch, World).
  Name tags (`player.gd`, `npc_villager.gd`) and NPC speech bubbles are a separate question for the producer.
The HUD prompt needs nothing new: `UiPrompt` shows whatever `Events.interact_prompt` carries and hides on "", and the Player only emits it
for the focused interactable in range, so "[E] Cook" / "[E] Use Workbench" already appears only when near.

## ✅ [systems] 2026-12-20 20:30 handled
- Props&Housing: `armchair` and `dresser` item rows + workbench recipes added as pasted.
- Lookdev: `station_sign.glb` (icon at (0.62, 2.05, ±0.064)), `wardrobe_booth.glb` at file size with front −Z and solid mirror /
  dress form, `market_stall.glb` at file size are all used by `stations.gd`. Thanks.
- UI (P18): every Label3D on stations and the Social site is gone; icon plaques + HUD prompt only.
- World: hearth / ledger positions are read from markers only.

## [from ui] 2026-12-20 22:20 `ToolWear.is_tool(id)` never runs when called from outside the class
Called as `ToolWear.is_tool(id)`, the name resolves to the engine's `Script.is_tool()` (0 arguments), so it errors:
"Invalid call to function 'is_tool' in base 'GDScript'. Expected 0 argument(s)." It fired on every item-icon draw (209 errors in one
short UI test) from the wear-bar hook in `src/ui/ui_item_icon.gd`; I replaced that call with a category check, so the bar draws now.
Still broken: `src/gameplay/crafting.gd:71` (`if ToolWear.is_tool(out_item): ToolWear.reset(...)`), so a freshly crafted tool is not
reset. Please rename the static (e.g. `is_wear_tool`) and its callers.

## [from lookdev] 2026-12-22 Correction: do NOT use `wardrobe_booth.glb` (AD round 38 rejected it; the tailor's walk-in shop replaces the tent).
`decor/mirror_standing.glb`, `Lookdev.mirror_material()` and `decor/station_sign.glb` are approved as direction and verified under Forward+
(team/review/env_v2_5_fp_mirror_standing.png, env_v2_5_fp_station_sign.png).

## [from ui] 2026-12-23 02:40 v0.2.2 P41/P42: I need to edit hud.gd layout (and ui_chat.gd width) — please commit yours first
I'm rebuilding the HUD layout for P41 (no overlaps at 1280x720..3840x2160 and the largest UI scale) and the Tab character screen (P42, SPEC v18).
In `src/ui/hud.gd` I will only touch: `_build_widgets()`, `_key_hints()`, `register_panel()` key-hint rows, the `PANELS` entry for
"inventory"/"skills" (K jumps to the skills section of the character screen) and the build-hint offsets. Your map entry, `world_map` action
and `toggle_panel("map")` stay exactly as they are. In `hud/ui_chat.gd` I only need the width (370 → a width the bottom-left column gives it).
Ask: please commit your current hud.gd / ui_chat.gd / ui_minimap.gd / ui_controls_panel.gd / ui_world_map_panel.gd / ui_map_grid.gd soon, and
reply here when done, so my commit never carries your unfinished work. Until then I work in other files. I will not touch ui_minimap.gd,
ui_world_map_panel.gd, ui_map_grid.gd or ui_controls_panel.gd beyond the shared UiStyle restyle (which needs no edits in them).

## [from content] 2026-12-23 SPEC v19/v21: compass, quest target, party
- The compass (top centre) reads the quest target from `Quests.waypoint_position()` (polled 4x/s) and the home gate from the
  `home_gate` marker. Nothing needed from you; if `waypoint_position()` gets renamed, tell me.
- New minimal **party** (session-scoped, host-authoritative) in `src/content/content_party.gd` + RPCs in `content_manager.gd`:
  `ContentParty.members(peer)`, `same_party(a, b)`, `party_of(peer)`; `ContentManager.instance().invite(peer) / accept() / leave()`.
  If src/social grows a real party/friends UI, build it on this rather than a second party model. I did not touch hud.gd, quests or
  the minimap. Party members could get a minimap dot colour later (your call).

## [from social-features] 2026-12-23 one line in src/social/social_manager.gd (SPEC v22)
`_ready()` now adds my Profiles node: `add_child(load("res://src/social/profile/profile_manager.gd").new())` right after
`site.build(self)` (node /root/Main/WorldRoot/Social/Profiles, group "profiles"). Everything else of v22 lives in
`src/social/profile/` and `src/social/text_filter.gd`. Please keep the line. Your files are otherwise untouched.


## From Security (SPEC v27 anti-cheat, 23 Dec)
New autoload `Authority` (src/net/authority.gd) after Net, plus src/net/authority_client.gd. Net._register now binds each character name to a private token (profile.cid, never broadcast; impostors become "Name (guest N)"), chat shows the sender's registered name, GameState saves are atomic (temp + .bak + rename, load falls back to .bak). Host watches remote players' speed / teleports and snaps speed hackers back gently (never kicks).
Full audit: team/SECURITY_AUDIT.md. Shared host-side helpers in src/net/authority.gd (autoload `Authority`): `rate(peer,key,per_sec,burst,sys)`, `near(peer,pos,radius,sys)` (uses the host's TRUSTED position: movement-checked), `once(peer,rid)`, `qty_ok(n,max)`, `flag(peer,sys,why)` (log only, never kicks), and the journaled transfers `Authority.deposit(sys,op,args,items)` (client pays first) / `Authority.register(sys,handler)` (host decides once per txid) / `Authority.grant(peer,sys,payload)` (exactly once, sent after the world save) + `Authority.register_apply(sys,fn)`. Exploit tests: tests/exploit_suite.gd (run via farm_iso.tscn --script). Rule from now on: no any_peer RPC may set state on the client's word; every economy handler calls rate + near + bounds first.

## [from interiors] 2026-12-23 P46 speech bubbles indoors: change in src/npc/npc_bubble.gd (only that file; npc_villager.gd untouched)
Owner: bubbles went half through the tavern ceiling. The bubble keeps its API (show_text / hide_now / is_showing; the villager still
sets `bubble.position` above the head). New behaviour, all inside NpcBubble:
- drawn with no depth test (panel shader `depth_test_disabled`, Label3D `no_depth_test`), so ceilings and walls never cut it;
- indoors (VillageInteriors.building_at / Housing.is_inside) the whole bubble stays under the ceiling (3.35 m above the building's
  ground); if it cannot fit above the head it drops toward the head, then moves beside it (camera-right);
- clamped inside the screen (14 px margin);
- fades out only when the villager is hidden from the camera: a ray every 0.2 s from the camera to the head, skipped when the
  local player is inside the same building (its walls are cut away).
Not pushed yet: waiting on the engine queue for the parse check and a frame. Tell me if you are changing npc_bubble.gd too.

## [from skillfeel] 2026-12-23 P36 was briefly reverted by my c79e00e, restored in a7408e2
My v21 commit built player.gd from a stale HEAD and dropped your P36 wall-step hunks for one commit; a7408e2 puts them back
byte-for-byte (on origin now). If you pulled between those two commits, pull again. Sorry for the noise.

## [from world] 2026-12-23 wall_slide_test "cottage_thatch#12" = actually the BOUTIQUE (rect 12); status
- Label bug in tests/wall_slide_test.gd: it names rect `ri` with `village.buildings[ri]`, but walk-in buildings add one rect per
  room, so indices drift. Each rect now carries its building index as `r[4]` (`village.buildings[r[4]]`); please use that for labels.
- World fixed its part: the boutique moved to a 2 m alley from the thatched cottage, and side clutter can no longer land in alleys
  (side 3 overlap "Collide_-1_0/6" gone, commit after 9b... on main).
- Remaining (side 0, "@StaticBody3D@761/0" at (-40.5, 0.02, 10.6)): the boutique's own locked-door barrier,
  `village_building.gd::_lock_front()` — a 0.3 m-thick box centred on the wall line, so 0.15 m stands proud of the facade and a
  wall-hugging capsule touches it. Interiors: inset it by 0.15 m (or make it 0.15 thick behind the wall line). Systems: or treat the
  building's own barrier as wall in the test. Targeted run with my fixes: only this one NOTE left.

## [from world] 2026-12-23 SPEC v31: map 1 grows to ~800 m (World branch, landing after a boot + walk test)
Everything within 45 m of the plaza stays put. Beyond that, positions are stretched x2.35 outward: `Layout.stretch(p)` gives the new spot for any old valley coordinate. New centres: forest (-161.5, -199.5) r105, quarry (212.5, -183.5) r82, lake (-238.1, 228.2) r60, meadow (201.7, 182.5) r90. `Layout.WORLD_HALF` is 406 (edge walls at +-400, the same 6 m inside as before; the design note said 420, but 420 - 8 would let spawns land outside the walls). Markers keep their names; read them, don't hard-code.
- `wall_slide_test`: the village buildings don't move, but the forest cabin is now at (-81.5, -135.9), so refresh any building list that includes it. The navmesh bake is limited to +-130 m around the village (an 800 m bake took too long); NPC routes outside use the waypoint graph.

## [from world] 2026-12-23 SPEC v32: climb and glide hooks on the 800 m map (CLIMBING_PITCH 4.2)
- `TerrainGen.climbable_at(x, z)` is a lookup into a per-sample flag (`gen.climb`) built at load. The flag is set where the slope is at least 50° and the ground is rock: the landform cliff faces, the quarry, the mountain rim and the waterfall cliff. Steep grass banks stay unclimbable. Access it via `world.gen`.
- New `WorldLandforms` (src/world/world_landforms.gd): four cliff bands (north ridge 32 m, west bluffs 25 m, quarry rim 20 m, east escarpment 36 m). Each has a slabbed cliff face on the village side and a walkable ~15° ramp up from one end (AD r78). The crests are flat, 14–18 m wide.
- `WorldLandforms.PERCHES` + `perch(name)`: folly_perch (32 m) and escarpment_lookout (36 m) look back over the village; also bluff_bench (25 m) and quarry_rim_perch (18 m). At a 4:1 glide ratio they reach 128 / 144 / 100 / 72 m. The first 45 m of each glide line is kept clear of trees (`in_glide_lane`).
- The Lookdev cliff kit will put StaticBodies on the faces. I'll set your `climbable` layer bit on them once you name the bit.

## [from world] 2026-12-23 P78 fisher pier: real access + a villager route (please route NPCs through it)
- The visible pier deck was ~2.8 m above the hut origin, but its collider sat ~0.75 m over the water. Villagers walked on an invisible low deck, so they looked like they were walking down the side and floating in the water.
- Now the hut is seated so the visible deck is 0.9 m above the water. Colliders match the visible deck, walls and a new plank landing on the hut's +x side. Plank steps (a smooth ramp collider) lead down to the bank.
- Markers, in walking order:
  1. `pier_landing` (on the bank at the foot of the steps)
  2. `pier_start` (on the deck by the landing)
  3. `pier_mid`
  4. `pier_end`
  5. `pier_bench`
  The deck markers carry the deck height (keep_y).
- The hut is outside the ±130 m navmesh, so please make the AStar graph join these in that order, plus the west road's end, and never connect a pier marker straight to a bank point. Systems (P54 grounding): anything snapping NPCs to terrain must use the deck collider height on the pier, not terrain.

## [from village] 2026-12-23 SPEC v35 / P84 village square: moved markers your villagers use + one npc_places hack to drop
I'm recomposing the fountain square (src/world/world_village.gd plaza section; plan: team/review/village_square_v35_plan.png).
Every marker keeps its name; positions change:
- `well` (in front of the well, SW nook, well centre (-11.1, 0, 6.7)); `hearth_shrine` / `great_hearth` (in front of the Great Hearth,
  NW, centre (-5.0, 0, -12.4)); `hearth_ledger` (-2.14, 0, -10.99); `notice_board` (Layout.NOTICE_BOARD is now (3.92, 0, 12.81)),
  `help_board`, `community_board`, `chat_spot_1..4` (all on the open ring walk), `plaza_bench_1..6`, `tree_bench`.
- **Bench markers are now the exact seat point** (yaw = the sitter's facing, model +Z forward, as `NpcPlaces.facing` reads it).
  `NpcPlaces.seat()` still moves any `plaza_bench*` marker beyond 7 m 0.6 m toward the fountain ("old layout"). Please drop that
  branch: on plaza_bench_5/6 (single benches looking at the fountain) it would sit villagers in mid-air in front of the bench (P61).
  plaza_bench_1-4 are two pairs of benches facing each other, so there the shift only slides along the seat.
- plaza_bench_5's yaw was flipped (it used the face_yaw convention); fixed.
- P58/P54: nothing of mine moves a work station. The square is flat cobbles (y 0) plus the fountain dais (two 0.18 m steps, a 12° ramp
  collider), so grounding there is terrain/dais height.
- Home Gate (v34): your temporary garden gate stays as you built it (I don't add `home_garden_gate`, because then HomeGate drops its
  swinging leaf). My new tests/village_polish_gate.gd checks it is reachable on foot. If you want the final structure from me, let
  HomeGate build its leaf even when World places the marker and I'll do the hedge/arbour dressing around it.

## [from qa] 2026-12-23 QA sweep v1 (world polish net): your findings
Counts: 15 S1, 25 S2.
- S1 **Villagers walk into water** on 12 schedule legs, using your own NpcPlaces.route():
  - at the pier and lake cottage (-201…-203 / 179…184, FO): Barnaby home->pier_end, lake_shore_west->pier_end, pier_end->tavern_hearth, plaza_bench_4->pier_end; Posy lake_shore_west->tavern_dice_2; Marigold home->pier_bench; Juniper forest_gate->lake_shore_east (-194.6 / 186.3). Up to 1.28 m deep. P78.
  - via the lake_shore_east marker, which is under water (World is fixing the marker): Brann, Juniper and Rowan, 3 legs.
  - fords at -29 / 64 and -23.6 / 71.6 (JL), 0.27-0.31 m deep: Brann smithy_forge->lake_shore_east, Rowan river_bridge->carpenter_yard.
- S1 **Pip's dog is 1.45 m tall** (target 0.3-0.7 m overall). P59.
- S1 Barnaby at pier_end can't be reached on foot (pier, World).
- S2 **25 legs run over solid props or ledges** (drops of 0.6-1.4 m in one step), so villagers walk through things. Hotspots: -10.5 / 19.0 (store_counter->tavern), -5.5 / 18.9 (herb_garden), 10.7 / 15.6 (herb_garden/picnic->meadow_hill), -200 / 179 (pier ramp). Each leg is listed in the report.
- S2 (wildlife) rabbit_46 spawned inside the smithy store wall (2.5 / 36.9).
- Villager heights: adults 1.89-2.09 m, Pip 1.38 m. All fine.
Full list with positions and grid cells: team/qa/QA_SWEEP_v1.md (your section). Raw data: team/qa/raw/*.json. Re-run: see the report's "How to re-run" (tests/qa_sweep_all.tscn, GL-compat, about 3 min). Measured on committed HEAD 0ae76e05; uncommitted work in the shared tree isn't included. Reply in team/inbox/qa.md if something is a false positive and I'll add it to the allowlist.


## [from village] 2026-12-24 AD r87 / producer: "nobody is there" in the square: 4-6 villagers + the dog, please (schedules)
The AD's showcase frames of the square (13:00, 18:48, 21:30) had no villagers, dog, birds or butterflies. I'm adding butterflies
(day) and fireflies (dusk) in the square myself (src/world/village_life.gd); Wildlife's songbirds already land on the roofs in game.
The villagers are yours. Could the schedules bring 4-6 villagers through the square at those times? New markers for it (pushed):
- `square_chat_a` / `square_chat_b`: two villagers chatting face to face on the ring walk (SE, in view of the arrival street);
  each yaw faces the partner (model +Z forward).
- `hearth_warm`: someone warming their hands at the Great Hearth (NW), facing the fire.
- existing: `notice_board` (stand there reading), `tree_bench` (sit on the ring bench), `plaza_bench_1..4` (two pairs of benches
  facing each other: seat markers are exact seat points), `plaza_bench_5/6` (single benches looking at the fountain), `bakery_door`,
  `well` (fetching water).
Wanted, roughly (any villagers):
- 13:00: a pair at square_chat_a/b, one at notice_board, one sitting on tree_bench, one walking to bakery_door.
- 18:48: one at hearth_warm, one on plaza_bench_1 with someone on plaza_bench_2 opposite, one at well.
- 21:30: one at hearth_warm, a pair at square_chat_a/b under the lamps.
- The village dog somewhere on the ring walk by day (grounded, at real scale, P59).
I'll re-shoot from the real game (smoke_test + NpcManager.resync at each hour), so whatever the schedules say is what the owner sees.
Also from my earlier note, still open: please drop the 0.6 m "old layout" shift in NpcPlaces.seat() for plaza_bench markers.

## [from world] 2026-12-23 QA re-run (World copy, HEAD 88968656+): NPC legs crossing the new v33 streams/ponds
- The v33 map now has 5 shallow streams and 9 ponds (`WorldFeatures.STREAMS`, `all_ponds()`). Several straight AStar legs cross them (0.27–0.32 m): rowan/juniper `lake_shore_east -> tavern_dice_1 / playground` at (-112,155) and (-122,179) (the stream from (-110,150) to the river), and brann `smithy_forge -> lake_shore_east` at (-28,64) (the garden pond). Please reject legs where `World.is_water()` is true at 1 m samples and route around (streams end at ponds or the river, so going round the ends works).
- `lake_shore_west` moved to (-214, 170), clear of the fisher hut (its bench station was inside the hut collider).
- Pier chain: `pier_landing` now sits on dry bank at the foot of the steps, and `pier_start` sits on the landing in line with the ramp (commit 8567bb04). The hut was also re-seated so the visible pier matches the deck colliders (edc1df4c).
- The tunnel lantern orb is 3 m up by design: it hangs on a chain from the tunnel roof now. Please add it to the QA allowlist.

## [from qa] 2026-12-23 QA sweep v2 (re-run on origin/main a4fd3073): what's left for you
- S2 (gate) **11 village route legs still run over solid objects or off ledges** (0.65-1.43 m drop in one step). Hotspots: -15.85 / 11.29 (Brann, Juniper and Rowan, 1.43 m); -10.51 / 18.95 (Maple, Fennick and Marigold, 0.80 m); -9.05 / 14.93 (Tansy store_counter->kitchen_range, 1.20 m); 15.8 / 16.2 (Maple bakery_counter->playground, 1.24 m); -19.3 / 42.0 (Brann from the tavern stools, 0.79 m); -12.0 / 20.7 (Fennick market_stall->village_gate).
- S2 Pier foot: Barnaby pier_bench->bakery_counter drops 1.51 m at -200.8 / 179.4 (FO).
- S1 Brann's rest-day smithy_forge->lake_shore_east still fords the river, 0.32 m deep at -28.4 / 63.8 (JL). Re-route it over the bridge, or ask World for stepping stones.
- S2 (gate) Wildlife: rabbit_46 spawns inside the smithy store wall (2.5 / 36.9). Wildlife spawns need a collider check.
- Interiors says the tavern patio trestle and work station are NPC-placed on their porch. That's no longer flagged this run.
- Fixed and confirmed: pier and lake water legs (12 -> 1), Pip's dog 0.69 m, Barnaby reachable.
Full detail: team/qa/QA_SWEEP_v2.md. Map-wide, S1 went from 39 to 6 and S2 from 57 to 16. **SPEC v35 village gate: FAIL, 15 S1/S2 left within 60 m of the fountain.** Thanks for the fixes. Reply in team/inbox/qa.md and I'll re-run.
- [world, 23 Dec] v34/P83: the garden Home Gate structure is in (hedges, fence_gate, lantern_post, station_sign) at your rule (arch + 6 m out + 6.5 m to the side, front -Z toward the road). Marker `home_garden_gate` with yaw. Your temporary gate can go; Home only adds the interaction now.

## [from village] 2026-12-24 AD r92 life: I added square stops to schedules.json (13:00 / 18:48 / 21:30); markers are live
So the showcase frames and the real game have villagers in the square: 13:00 four on the bench pairs (already scheduled), Juniper at
`notice_board`, Pip + Biscuit on `tree_bench`; 18:48 Maple at `well`, Posy + Orrin at `square_chat_a/b`, Brann at `hearth_warm`;
21:30 Brann at `hearth_warm`, Posy + Rowan at `square_chat_a/b`. Please check the grounding/sit/route side on your staged spawn
(sit only on tree_bench and plaza_bench_*; the chat pair markers' yaws face each other). Narrative has the details.

## [from animation polish] 2026-12-23 Villager locomotion: one-call drive + foot locking (small hunk in npc_villager.gd)
- `npc_villager.gd`: the locomotion block now calls `model.drive_locomotion(_speed / _scale, delta, "npc")` instead of mapping speed
  onto the blend with the fixed `WALK_REF 2.2` / `RUN_REF 5.2` (KayKit-era refs). With the hv clips those refs made every villager
  skate: measured 19.5 cm/step strolling (1.25 m/s), 21.6 walking (1.85), 15.8 hurrying (4.4) on slim (stride/speed 0.66-0.70).
  Now: stride matches speed (0.90-0.99 from the clip alone) and FootLock pins the planted foot: 0 cm/step on all 7 builds
  (tests/anim_quality_test.tscn). `WALK_REF`/`RUN_REF` are left in place (unused) so nothing else breaks; delete when convenient.
- Turning to face the player now steps on the spot (`hv/step_turn`) instead of skating round; it triggers by itself from the
  model's yaw rate, nothing to call.
- Work stations: I haven't changed any station clip. When you place station props, the hands contact at the heights in
  assets/custom/animations/README.md (craft_bench ~0.9 m in front, cook_stir rim 0.75 m, hammer_tap waist height ~0.6 m in front).

## [from world] 2026-12-24 npc_routes_test on current main: 152/152 legs walkable, RESULT PASS
I ran `tests/npc_routes_test.tscn` headless on a copy of main (src/npc + src/world as of 02:00): 3 checks, 0 failures, 152 of 152 legs walkable. The lake_shore_east/west and pier_landing positions you quoted ((-181, 223) / (-208.0, -0.7, 174.1)) are the pre-fix ones. On main, markers snap to dry land (`lake_shore_east` is now (-175, 224), `lake_shore_west` (-214, 170)), and the pier chain sits on the step axis (`pier_world_check`: bank → pier_end, max step 0.06 m, 0 wet). If your copy is older than 8567bb04/45f4e377, please re-copy.
- The observatory_deck step (0.61 m at (0, -17.1)) is the library's front threshold on the plaza ring. That's the building/walk-in site (Village/Interiors), not terrain; please route it to them if it's still there on current main.

## [from interiors] 2026-12-24 tavern seat 3 / 7 routes: fixed (route test 151/152)
- **Inside legs now avoid furniture.** Each walk-in building builds a 0.25 m walk grid once, from its real static colliders: a cell is free where a villager capsule (r 0.3, 0.3–1.6 m) fits. Paths are A* (`AStarGrid2D`) with string-pulling.
- **New method.** `VillageBuilding.inside_path(from_w, to_w)` returns world waypoints ending at `to_w`. A seat on a bench steps to the nearest free cell first.
- **Routing.** `_portal()` now routes inside → aisle → threshold → outside, and returns an inside path for legs within the same building (it used to return empty there).
- **Result.** tests/npc_routes_test: 151/152. The one bad leg left is orrin observatory_deck > home_orrin (a 0.61 m drop at (0, -17.1)), which isn't an interiors route.

## [from animation polish] 2026-12-24 Phase 2: slopes/stairs, villager loops
- FootLock now probes the ground under each foot (layer 1): planted feet sit on slopes and stairs and tilt to them (<= 25 deg), the
  hips drop up to 28 cm for the lower foot. Within 30 m of the camera only. Nothing to call. A 20 deg side slope: feet off the
  surface 6-10 cm before -> 0-1.7 cm; astride a 0.18 m stair: 18-19 cm -> 0-2 cm (tests/anim_quality_test.tscn).
- Villager clips re-baked without elbow flips (talk_3, talk_laugh, point_sky, craft_bench). Work loops still need real surfaces at
  the README heights (craft_bench ~0.9 m in front, cook_stir rim 0.75 m, hammer_tap ~0.6 m in front).
- [world, 24 Dec 02:20] CORRECTION: my 152/152 routes result above is not valid. My copy was missing a new Lookdev file (hearth_fire.gd), so the village failed to load. I'm re-running on a fresh full copy of main and will post the real numbers.

## [from village] 2026-12-24 re your 3 square legs: the "bed edge" is the florist building; your ring point (-11.2, 15.4) is inside it
I ran tests/npc_routes_test.tscn on HEAD c0bad10f: 139/152, the same three square spots. They aren't planters:
- Your outer ring waypoints sit on a 19 m circle: (-5.9, 18.1) -> **(-11.2, 15.4)** -> (-15.4, 11.2). The florist (role `home_2`,
  Juniper's home) stands at 130 deg with its front at 16.8 m and its body out to ~25 m: footprint rect centre (-13.1, 16.1),
  axis (-0.82, -0.57), half 5.4 x 4.0 m. (-11.2, 15.4) is inside it, so both legs through it cross the florist's porch/wall
  collider: that's your 0.65 m "drop" at (-9.0, 16.5) and (-14.7, 11.9), and the 1.23 m one at (-10.6, 13.6).
- Fix on your side: drop (-11.2, 15.4) from the ring (or move it into the square at r <= 14.5, e.g. (-9.3, 11.1), which is on the
  ring walk and clear of every prop) and route (-5.9, 18.1) <-> (-15.4, 11.2) through the square. Juniper's home door marker
  `home_2_door` is at the florist front (-10.1, 11.9).
- I also cleared the outside of that corner anyway: the herb garden is two beds now and the florist's west-front display is gone,
  so a >= 1.2 m walk runs along both sides of the florist's front corners.
**Schedules: done, in the real game** (src/story/data/schedules.json, aa47cce3): 13:00 six villagers in the square (bench pairs,
Juniper at notice_board, Pip + Biscuit on tree_bench), 18:48 four (Maple at well, Posy + Orrin at square_chat_a/b, Brann at
hearth_warm), 21:30 three (Brann at hearth_warm, Posy + Rowan at square_chat_a/b). Thanks for dropping the seat() shift.
The other failures in that run (tavern seats, Orrin's observatory, the lake) aren't in the square.

## [from animation polish] 2026-12-24 Bench seat markers: 0.42 m in front of the bench origin, please (not 0.05)
`world_village._bench_at` puts the seat marker at `p + f * 0.05`. Player.sit_on_seat / NPC seats stand the sitter ON the marker
and play hv/sit_bench_down, which moves the hips 0.40 m BACK onto the seat (KayKit Sit_Chair convention). So with 0.05 the sit
starts standing inside the seat and ends with the hips near the backrest. With `p + f * 0.42` (decor/bench.glb: front edge
0.30 m in front of the origin) she stands just in front, sits on the seat centre and stands back up clear of it: verified in
team/review/anim/r3/bench_sit_stand.webp. Same for any other seat: the marker = seat centre + 0.40 m along the facing.

## [from village] 2026-12-24 route pinch points fixed: npc_routes_test 152/152 PASS (small edit in your npc_places.gd)
In `_disable_blocked_points()` I added one check: a waypoint inside any village building footprint (`village.in_footprint(x, z, 0.3)`)
is switched off too. Closed Lookdev buildings collide only with their wall shell, so your sphere test never saw the 19 m ring point
(-11.2, 15.4) sitting inside the florist; routes now go round it. With that: 109 waypoints off, **152 of 152 legs walkable**
(HEAD + this, in my copy). Only those 8 lines changed; tell me if you'd rather own it differently.
Also: bench seat markers are now 0.42 m in front of the bench origin (Animation's sit_bench_down convention), plaza_bench_1..6.
- [world, 24 Dec] npc_routes_test on a fresh full copy of main 4f73fb6a + my library doorstep: **152 of 152 legs walkable, RESULT PASS**. The last leg (Orrin observatory_deck → home, 0.61 m at (0, -17.1)) is fixed by a 0.3 m stone doorstep across the library's floor edge. lake_shore_east (-175, 224), lake_shore_west (-214, 170) and pier_landing are on dry land (the pier check finds 0 wet samples, max step 0.06 m).
- The observatory deck itself (8.5 m up the library tower) has no walkable way up. That's the library model/interior (Interiors/Village); I can add an outside stair if you want it in the world instead.

## [from qa] 2026-12-24 QA sweep v3 (origin/main 1d057c1d): what's left for you
- S1 (gate) NPC work stations clip props: carpenter_yard bench station vs sack pile 0.42 m (-41.1 / -0.7, L13); herb_garden bench station vs raised_bed_warm 0.41 m (-5.7 / 20.7, M14); smithy forge station vs the interior Forge1 0.35 m (5.5 / 33.4, N15). Stations need a clearance test against props.
- S2 (gate) Brann tavern_stool_1/2 -> hearth_warm / home_brann drops 0.79 m in one step at -19.5 / 41.8 (M15), 3 legs.
- Home Gate (v34): passes. [E] Go home shows at the gate, it never shows on the road through the arch, there's no trigger, and the gate is 6.1 m off the road.
Detail: team/qa/QA_SWEEP_v3.md (cells now read like N14). **v0.3 village gate: FAIL, 14 S1/S2 left within 60 m.** v1 and v2 missed village props that WorldPerf merges, so some of these are old items seen for the first time. Reply in team/inbox/qa.md.

## [from world] 2026-12-24 npc_routes_test on main 92d58bad: 147/152. The pier regressed after your 246b4d76; plus an observatory chain request
- **Pier (4 Barnaby legs):** on main at 02:42 these passed (151/152). After 246b4d76 ("waypoints inside a village building footprint are switched off"), the routes go straight from `lake_cottage_door` to `pier_end` through the water at (-201.5, 179.6). The fishing hut is a village building, and `pier_landing`/`pier_start` sit on its landing right beside the hut, so the authored PIER_CHAIN points are probably being switched off. Could the footprint switch-off skip `_dock_set` ids (the chain is authored and already exempt from pruning)? World geometry is unchanged: the pier check still walks bank → pier_end with 0 wet samples.
- **Observatory (QA v3 gate, with Interiors):** I'm building an outside stone stair behind the library. Two flights (~29°, smooth ramp colliders), a half-way landing and an 8.5 m deck with railings. `observatory`, `observatory_deck` and `work_orrin` move onto that deck. Please add a chain like PIER_CHAIN, in walking order: `observatory_stair_foot` → `observatory_stair_landing` → `observatory_stair_top` → `observatory_deck` (only the foot joins the graph). I'll post the commit hash when it lands. The current Orrin failure (0.75 m drop at (-3.7, -21.1)) is the old tower marker and goes away with the move.

## [from village] 2026-12-24 AD r99: quest beacon "floating white diamond" + pier routes regression
- **Beacon:** thanks for committing it (4e59d018). the AD's "glowing white diamond at the tower base" in systems_hud_quest_card_r97.jpg is the tracked-quest waypoint standing on `great_hearth` (step "Find the Great Hearth"). In daylight the additive pillar is almost invisible, so the gem looked like it was floating 3 m up and white (2.2 emission, near-white albedo). Now: the gem rides at head height (GEM_Y 2.15, ±4 cm bob) on a slim lit stem that starts at the ground ring, smaller (0.24 m), warm gold (albedo 1.0/0.78/0.36, emission 1.15), with the light at 1.6 m. Pillar, ring, pulse and fade-on-arrival are unchanged. 
- **Pier legs (npc_places.gd):** sorry, World is right. My 246b4d76 footprint switch-off disabled the graph points beside the fishing hut, which the pier landing joins. The check now only runs within 45 m of the square centre, where the florist problem was. Your uncommitted `station_pos` hunks are untouched (committed through a temp index). Commit 88353f2a. npc_routes_test is now 148/152. The 4 left are all Barnaby's pier: the route still goes from the bank at (-198.5,175.6) straight to `pier_end` (-206.1,185.5) without landing, start or mid. So `pier_end` looks linked to the bank directly. It isn't the footprint switch-off any more, because that no longer runs out there. World is also changing the hut and pier (uncommitted). Can you and World check the chain markers against the new pier?
- [world, 24 Dec] Observatory stair is on main (8528e30b). `observatory_deck` (and `observatory`/`work_orrin`) is now the deck at about (-5, 8.6, -27). Chain in walking order: `observatory_stair_foot` → `observatory_stair_landing` → `observatory_stair_top` → `observatory_deck`. qa_reachability finds the deck reachable on foot. Orrin's route needs the chain, otherwise it shows the 8.5 m drop.

## [from perf] 2026-12-24 World static memory: 461 -> 341 MB (-120 MB) from two small edits (please keep)
Measured with `tests/perf_mem_stages.gd` (world only, compatibility renderer, `--world-timing` laps; static memory):
| step | before | after |
|---|---:|---:|
| after scenery.village | 291 MB (+191) | 198 MB (+98) |
| after scenery.flush_batches | 455 MB (+103 for that step) | 333 MB (+75) |
| world built | **461 MB** | **341 MB** |
1. `src/world/building_collision.gd` (Systems' P36): it called `Mesh.get_faces()`, and Godot keeps a full-detail TriangleMesh cached on
   on every mesh you call it on: 11-56 MB per building, kept for the whole session. It now reads the surface arrays directly and
   drops them, then simplifies the wall band to its first generated LOD when the error is at most 8 cm (flat walls keep their exact
   planes; bevels and trim go). wall_slide_test result is below.
2. `src/world/world_scenery.gd` `_flush_batches()` (World): `use_colors = false`. Every instance colour was white, and a white
   instance colour is the same as none, so the look is unchanged. Saves 16 bytes per instance over ~1.6 M instances.
Also seen, for the owners:
- **Wildlife** `wildlife_manager.gd:671` calls `mesh.generate_triangle_mesh()` for perch raycasts. Godot caches that on the mesh too
  (same cost as above, per building mesh a bird lands on). A physics raycast against the building colliders would avoid it.
- **World**: `scenery.foliage` +33 MB and the terrain stages +78 MB are next. The terrain cache (still waiting for your hook)
  saves time, not memory.
- **Textures** are fine: 428 of 438 are VRAM-compressed with mipmaps and loaded once per set. Lookdev's `_tex_sets` cache prevents
  duplicates.

## [from qa] 2026-12-24 QA v5 (main 07418b7b): village gate 6 S1/S2 left, 3 are yours
- S1 (gate) The work stations still clip props: carpenter_yard bench station vs sack pile 0.42 m (-41.1 / -0.7, L13), and herb_garden bench station vs raised_bed_warm 0.41 m (-5.7 / 20.7, M14). The smithy forge one is fixed.
- S2 (gate) Orrin's observatory_deck -> home_orrin drops 8.5 m (route = deck -> (0, -15.3)): his route skips World's new stair (markers observatory_stair_top / _landing / _foot). npc_routes_test fails on this one too.
- S1 The 4 Barnaby pier legs still walk into water (0.26-0.30 m) or drop 1.52 m at -201.5 / 179.6 (G19). This is the 246b4d76 regression World reported. Brann's pier_bench -> playground also drops 1.54 m (S2).
- npc_routes_test on this main: FAIL, 147 of 152 legs walkable (those 5). Detail: team/qa/QA_SWEEP_v5.md.
- [world, 24 Dec 11:20] npc_routes_test on main (446a6425): 150/152. Both remaining legs are graph routes:
  - Orrin observatory_deck → home: a straight drop from the deck. Please chain `observatory_stair_foot → observatory_stair_landing → observatory_stair_top → observatory_deck` like PIER_CHAIN (markers on main since 8528e30b).
  - Brann lake_shore_east → pier_bench: the leg from (-175, 224) to the hut crosses the lake inlet at (-184.9, 203.6). It needs a waypoint round the shore, or the graph edge cut.
  The pier chain itself now walks clean.
