# Hearthvale QA report: v0.1 playtest build
Independent QA lead, 2026-12-20 ~16:40. This is a cold review: code read against SPEC v1–v10, plus one engine run
(`tests/integration_playtest.tscn`, after the 16:23 machine restart): **pass=128, fail=2, errors=169**.
All bugs are filed as `[QA]` entries in `team/inbox/<team>.md`. I fixed no code myself.

## Playtest blockers (ranked)
| # | Blocker | Where | Owner | Fix |
|---|---|---|---|---|
| 1 | Social goals script fails to parse. The Community Goals backend is null, and SCRIPT ERRORs flood the log every tick (1342 in one run) and on every gather/farm report | `src/social/social_goals_local.gd:191` | Social (Integration may apply) | `var pct: float = float(g.progress) / maxf(1.0, float(g.target))` |
| 2 | Tilling through the real tool flow failed in the integration run. The aim was correct (tile 11,11), but the tile wasn't tilled. Tilling is the first farming action every player does | `farm_manager.gd:978` `use_tool_with` → `player.play_tool_swing` | Integration to verify by hand → Farm/Player | Reproduce in a windowed build. Suspects: `_working` stuck, or the one-shot tool_impact path |
| 3 | Quit, relaunch and load **deletes items** registered only at world build: SocialItems decor (tulip_bed, cosy_birdhouse, hydrangea_bush, bunting, lights, …) and painted_boat, star_globe, hearth_brazier. These are the bundle and token rewards | `autoload/inventory.gd:136` drops unknown ids; the menu loads the character before WorldRoot exists | Gameplay (item_data.gd) | Load social_items.gd items() and build_catalogue.gd item_defs() in item_data's partner loader (like fishing_items) |
| 4 | Chest deposits look like they vanish: the item leaves the bag and the chest grid doesn't update | `src/ui/panels/ui_chest_panel.gd:57` ignores `chest_changed("")` emitted by `farm_manager.gd:1536` | UI | `if uid == "" or uid == _uid(): _on_changed()` |
| 5 | "[E] Plot Permissions" on your own sign does nothing (the panel doesn't exist). Collector displays can't be opened. All of SPEC v7 (presets, flags, log, restore) has no UI | `farm_sign.gd:76` → `open_panel("plot_permissions")`, `farm_building.gd:228` → `"display"`; neither is in `hud.gd` PANELS | UI (Farm API is ready) | Minimal panels, or hide those prompts for v0.1 |
| 6 | Log spam from deferred `juice()` on freed buttons (80 errors per crafting session) | `src/ui/ui_style.gd:257` | UI | Deferred lambda with an `is_instance_valid(b)` check |

## New-player path: traced through the code
| Step | Real path (input / UI / prompt) | API | Persists | Result |
|---|---|---|---|---|
| Main menu → character creator | Menu screens → `UiCharacterEditor` → `_on_created` | StartingKit.give, save_character | char json | PASS |
| Host solo world | "Play solo" → `Main.start_host(false, name, load)` | GameState.new_world/load_world, Net.host(offline) | world json | PASS |
| Spawn | WorldRoot PARTS → Players | Net.local_player | position (per character, not per world: minor) | PASS |
| First quest | mq1_1 auto-starts, visit `hearth_shrine`, talk to Orrin ([E] on villager) | Quests.report / NPC talk_hook | profile.quests | PASS (WARN: villagers hidden indoors give no prompt, so talk_to is blocked at those hours) |
| Claim plot | [E] "Claim this plot" on the plot sign | Farm.claim_plot → host `_rq_claim` | world.plots | PASS |
| Buy soil | Shop stall → shop panel (garden_plot 25c; mq1_1 also rewards 4) | Shop.buy | bag | PASS |
| Place soil | Hotbar item / B build panel → build mode, grid; Z toggles free placement | Farm `_rq_place` | world.plots.buildings + tiles | PASS |
| Till | Left click with hoe → `use_item` → `use_tool_with` | `_rq_tiles` till | tiles | **FAIL / unverified** (blocker 2) |
| Plant / water / harvest | Left click with seeds or can; [E] "Harvest" on a ripe crop tile | `_rq_tiles` | tiles | PASS (WARN: 2+ watered days; sleep only after 18:00, so ~30 min of real play to a first harvest) |
| Chop / mine / forage | [E] on node, tier gating toast | Resources request_hit, grace window | world.nodes / node_grace | PASS |
| Fish / bug catch | Rod at water, net via use_item | Fishing session, Resources.bugs | fishing journal in profile | PASS |
| Craft at workbench | [E] workbench → crafting panel | Crafting.craft (Recipes) | bag, XP | PASS (errors from blocker 6) |
| Storage / chest | Craft a chest (8 plank + 2 log), place it, [E] → chest panel | Farm storage_put/take (host pool) | world.farm_storage | PARTIAL (blocker 4) |
| Sell | Shop panel sell list | Shop.sell_slot | coins | PASS (no bundle badge or confirm, SPEC v9) |
| Build room | Buy blueprint → use from hotbar → attach mode (R/T/X/Z/Esc) | Housing `_rq_attach` (checks Farm.can "build") | world house data | PASS |
| Save → quit → load | Pause → leave (saves), menu → pick char → pick world | save_character / save_world | all of the above | PARTIAL (blocker 3; the integration test only reloads in-process and misses it) |

Also checked: Help Board and Trading Post (escrow trade; host-side), PASS in the integration run. Community Goals FAIL (blocker 1).
Bundles and the Ledger PASS. Events and weather PASS (rain waters soil).

## Major issues (not blocking a solo playtest)
- **Bundle badge and the "sell anyway?" confirm are not implemented** (SPEC v9). `QuestBundles.needed()` exists, but UI never calls it. → UI
- **Collection Journal (SPEC v7.3)** doesn't exist as such. There is a fishing journal (F) and a quest journal (J). → producer to decide scope
- **Identity = character name** for plots, storage pools, perms and collection boxes. A joiner who creates a character named after an
  offline friend gets that friend's plot and storage. A name clash renames the joiner to "Name (peer_id)", so their plot is orphaned the
  next session. Acceptable for a friends-only LAN v0.1; needs a stable id before public co-op. → producer/core
- **Client characters only save on leave or quit.** Autosave is host-only (`game_state.gd:39`), so a client crash loses the whole session. → core
- **Co-op trust model:** host handlers trust client-owned inventories. Examples: `_rq_store_put` stores whatever id/qty the client claims;
  housing `_rq_attach` builds before confirming the client still has the blueprint and materials (removal can silently fail).
  That's OK under SPEC's "co-op trust is fine", but it's a dupe vector. Plot permissions **are** enforced on the host
  (`check_tile`, `check_place`, `_rq_set_perms` owner check, Housing `can(...,"build")`). Good.
- `weather_manager.gd:232 _rq_force` is any_peer with no sender check, so any client can force storms. → Weather
- `node_grace.who` uses peer ids, so rejoining within the window allows a double harvest. → Gameplay

## Minor issues
- Name tag font path doesn't exist (`player.gd:742`). Use `fredoka-latin-600-normal.woff2`. → Player
- `last_position` is per character, not per world: joining a friend puts you at your home-world coordinates. → Player/core
- Marker `hearth_ledger` is missing. Quests use a fallback offset from the shrine. → World
- Missing assets with fallbacks: `nodes/moonpetal.glb`, `icons/hearth_token.png`, `environment/ledger_lectern.glb`,
  `characters/merchant.glb`, `characters/villager_pip.glb`. → Art / Lookdev / Charart
- Key map is fine overall. Actions added at runtime: journal J, fishing_journal F, fishing_bait Q, photo_mode P, build_free Z, build_remove X.
  X is also `sit`, but the player ignores it in build mode. Hotbar 1–9 is handled both by the player and by HUD actions (harmless).

## Contracts checked (OK)
- Item ids: every id referenced by recipes, bundles.json, quests.json (rewards and objective targets), community_goals.json, shop,
  starting kit, build catalogue and event rewards resolves to a registered item (static scan, 208 ids).
- Events bus: every emitted or connected `Events.*` signal is declared in `autoload/events.gd`. No orphans.
- Team signals that Quests hooks (fish_landed/fish_caught, bug_caught, crafted, crop_planted/harvested, building_placed,
  room_built, event_attended, secret_found, talked_to) all exist with compatible args (handlers are variadic).
- GameState.world keys (`plots, nodes, node_grace, fishing, weather, events, social, farm_storage, farm_returned`): each writer
  creates its key with a default in `_ready`, so old saves load. Per-character progression (quests, bundles, social, fishing, npc, unlocks)
  lives in `GameState.profile`, saved whole with the character (matches SPEC v9.1).
- WorldRoot PARTS order: Quests, Social and Events find HUD/Players late (on world_ready, or by re-hooking), so the order is safe.
- res:// literals in code: the only missing files are the guarded assets listed above.

## Fix first (for Integration, max 10)
1. Social one-liner: `social_goals_local.gd:191` (blocker 1).
2. Hand-check the real hoe till, and fix whatever blocks it (blocker 2).
3. Register social_items and build_catalogue items in `item_data.gd` (blocker 3), and add a fresh-process reload to `save_reload`.
4. Chest panel refresh one-liner, `ui_chest_panel.gd:57` (blocker 4).
5. Plot Permissions and Display panels, or hide their prompts for v0.1 (blocker 5).
6. `UiStyle.maybe_juice` freed-button guard (blocker 6).
7. Playtest pacing: allow sleeping at any time (or add a "skip to morning" option) in the playtest build.
8. Hidden villagers: keep quest givers talkable or knockable during quest steps (NPC).
9. Client-side character autosave (core).
10. Bundle badge in UiSlot plus the sell confirm (UI). This is the main visible link between bundles and the rest of the economy.
