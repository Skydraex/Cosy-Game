# Gameplay (src/gameplay/)

Items, tool tiers, gathering nodes, bugs, village stations, shop, crafting, cooking, eating, sfx fallback.
Entry point: `resource_manager.gd` → node `/root/Main/WorldRoot/Resources`.

## Files
| file | what |
|---|---|
| `item_data.gd` | full item table (~162 items incl. partner items appended from src/fishing, src/events and src/story/data/story_items.json) loaded by ItemDB. Models from `tools/art/item_models.json` override `MODELS`; tiered tools pick `assets/custom/tools/<id>.glb` when it exists. |
| `tiers.gd` (`GameplayTiers`) | 5 tool tiers, `best_usable(kind)`, `usable_tier(kind)`, `requirement_text(kind, tier)`, `tool_id/tool_name`. |
| `starting_kit.gd` (`StartingKit`) | `give()`: 7 tools, 15 carrot + 10 potato seeds, 10 worms, 200 coins. |
| `bug_catch_card.gd` (`BugCatchCard`) | UNUSED since DESIGN v14 (no catch cards). First catch of a bug species now plays a short show-the-catch beat (`bug_spawner._show_new_species`, shared with fishing's `fishing_showcase.gd`). |
| `node_health_bar.gd` | DESIGN v14 world-anchored health bar over a node (no class_name: `preload`). `show_for(node, height, frac, chunk, hint)`. |
| `SKILL_FEEL_BRIEF.md` | One-page target for how chopping, mining, fishing, bugs and foraging should feel. |
| `node_defs.gd` (`GameplayNodeDefs`) | species table for trees/rocks/forage (tier, level, hp, xp, drops, respawn, model paths). |
| `resource_node.gd` (`ResourceNode`) + `node_tree.gd`, `node_rock.gd`, `node_forage.gd` | gatherables (interaction contract, swing loop, juice). |
| `resource_manager.gd` | spawns nodes / bugs / stations, host-authoritative depletion RPCs, respawns, eating, left-click net. Signals `bug_caught(bug_id)`, `crafted(recipe_id, item_id, qty)` for Quests. |
| `stations.gd`, `station.gd` (`GameplayStation`) | market stall, wardrobe booth, workbench, cooking stove, notice board (how-to-play). |
| `bug_spawner.gd` (`BugSpawner`), `bug_critter.gd` (`BugCritter`) | local cosmetic bugs, flee/sneak, net swing + catch. |
| `shop.gd` (`Shop`), `recipes.gd` (`Recipes`), `crafting.gd` (`Crafting`) | economy. |
| `buffs.gd` (`GameplayBuffs`) | Well-Fed buff (+25% gathering damage, easier fishing). |
| `sfx.gd` (`Sfx`) | `Sfx.play(name, pos)`; delegates to `Audio.play` when `src/audio/audio.gd` exists, else procedural synth. |
| `ambience.gd` | procedural music loop + birds + crickets (disabled once the Audio team's audio.gd exists). |
| `fx.gd` (`GameplayFx`), `gp_assets.gd` (`GameplayAssets`) | particles, popups, ripples, shake; model loading with fallbacks. |

## Station rules after the v0.1 playtest (P14, P18, P19)
- Signs: Lookdev's `decor/station_sign.glb` (carved post, hanging board) with the station's ICON painted on both faces
  (`GameplayAssets.icon_quad / icon_plaque / build_sign(icon)`); no Label3D text on any station. The HUD prompt names it when near.
- Market = Lookdev `market_stall.glb` at file size; Wardrobe = Lookdev `wardrobe_booth.glb` at file size (front −Z; pavilion,
  mirror and dress form are solid). No KayKit buildings for visible structures.
- Worktops are 0.92 m (`WORKTOP`): stove and kitchen table are scaled to it; `workbench.glb` already has its top at 0.95 m (the
  1.80 m in the audit is its tool rack).

## Public API
- `StartingKit.give()`
- `Shop.stock()`, `Shop.stock_in(cat)`, `Shop.CATEGORIES`, `Shop.buy(id, qty) -> bool`, `Shop.sell_slot(slot, qty) -> bool` (qty<=0 = whole stack),
  `Shop.sell_item(id, qty)`, `Shop.sell_all(category) -> int`, `Shop.buy_price(id)`, `Shop.sell_price(id)`, `Shop.is_locked(id)`, `Shop.lock_reason(id)`.
- `Recipes.all()`, `Recipes.for_station("workbench"|"cooking")`, `Recipes.get_recipe(id)` — `{id, station, inputs, output{item,qty}, skill, xp, level, group, name, time}`.
- `Crafting.craft(id) -> bool`, `Crafting.can_craft(id)`, `Crafting.missing(id)`, `Crafting.level_ok(id)`, `Crafting.lock_reason(id)`, `Crafting.max_crafts(id)`.
- `Recipes.is_learned(id)` — recipes with `"unlock": "quest"` need their id in `GameState.profile.unlocks.recipes`.
- `GameplayTiers.best_usable(kind)` — use instead of `Inventory.best_tool` (respects level gates).
- `Sfx.play(name, pos = null)`.
- Resources node: `nodes{id: ResourceNode}`, `send_hit(id, dmg)`, `eat(item_id, player)`, `bugs` (BugSpawner), `stations`, `spawn_points(kind)`.
- Stations emit `Events.open_panel("shop" | "wardrobe" | "crafting" {station} | "notice" {text, title})`.

## Tool tiers (use + craft gate)
| tier | name | level | craft materials (+ previous-tier tool) |
|---|---|---|---|
| 1 | Worn | 1 | shop |
| 2 | Copper | 3 | 3 copper_bar, 6 log |
| 3 | Iron | 6 | 4 iron_bar, 5 oak_log |
| 4 | Gold | 10 | 5 gold_bar, 5 maple_log, 2 maple_sap |
| 5 | Starsteel | 15 | 4 gold_bar, 6 crystal, 6 elder_log |
Rods and nets add 4×tier fiber. Recipes use the tool's own skill (axe → Woodcutting). The chain is deadlock-free:
each tier only needs materials the previous tier can gather (SPEC's indicative table had circular needs, e.g. starsteel pickaxe ← starsteel ore).

Damage per swing = `GameplayNodeDefs.hit_damage(tool tier, node tier, level, buff)` = (1 + 0.6·(tier−1)) · (1 + 0.03·(level−1)) · 1.25 if Well-Fed
(steps in `TUNING.tier_damage_step` / `level_damage_step`; a tool below the node's tier does `TUNING.weak_tool_damage`, 0 by default). Every tier above the node's tier adds a 35% chance of +1 main drop; skill adds 2%/level.

## Nodes
| node | tool tier / level | hp | xp | drops | respawn |
|---|---|---|---|---|---|
| birch | axe 1 / WC 1 | 4 | 15 | log 2–3, fiber 30% | 2 days |
| oak | axe 2 / WC 3 | 6 | 28 | oak_log 2–3, log 40% | 2 days |
| maple | axe 3 / WC 6 | 8 | 45 | maple_log 2–3, maple_sap 60% | 2 days |
| elder | axe 4 / WC 10 | 10 | 70 | elder_log 2–3, fiber | 3 days |
| starwood | axe 5 / WC 15 | 12 | 110 | starwood_log 1–2, crystal 20% | 3 days |
| stone | pick 1 / M 1 | 4 | 12 | stone 2–4 | 1 day |
| copper | pick 1 / M 1 | 5 | 18 | copper_ore 1–2 | 1 day |
| iron | pick 2 / M 3 | 7 | 30 | iron_ore 1–2 | 1 day |
| gold | pick 3 / M 6 | 9 | 48 | gold_ore 1–2 | 1 day |
| crystal | pick 4 / M 10 | 11 | 75 | crystal 1–2 | 1 day |
| starstone | pick 5 / M 15 | 13 | 120 | starsteel_ore 1–2, crystal 25% | 1 day |
| berry bush / mushroom / flower / herb / fiber | hands | 1 | 6–10 | 1–4 | next 6am / 1 day |
Matching tier = 4 hits on every tree; a tier higher ≈ 3.
Bugs by net tier: 1 ladybug, butterfly · 2 beetle, dragonfly · 3 moth, firefly (night) · 4 jewel_beetle · 5 starwing (night).

## Economy (sell / buy)
Seeds buy 8–40 (sell half); crops 16–95. Logs 4/9/16/30/70, sap 20; ores 10/18/35/80, crystal 60; bars 36/62/125/280 (smelting 3 ore + fuel is always ≥ value of inputs).
Fish 12–280, bugs 14–220. Meals 58–165 (always worth more than ingredients). Furniture buy 25–150. Soil plot 25, bed 120. Blueprints 400 / 1200 / 4000 (Housing's prices).
Bait (Fishing team's data): worm 4, cricket 10, glow grub 26 (Fishing 4), star lure 70 (Fishing 8) in the shop; star lure / moonbait also crafted. No item can be bought for less than it sells for (tested).

## Node lifecycle (DESIGN v5) — tunables in `node_defs.gd` `TUNING` + `RESPAWN`
READY → (hp 0) **GRACE** → **GONE** → READY.
- **GRACE** (`grace_seconds` = 60 real s): the tree lies felled (stump visible), the rock sits cracked and sunken, the forage patch looks picked over.
  Everyone who helped is already rewarded; any other player who hasn't harvested yet gets one swing/pick for their own full harvest
  (prompt "Gather Logs from Oak Tree" / "Gather from Broken Iron Vein"). Host tracks `GameState.world.node_grace[id] = {until, who}`.
  If every player in the session has harvested, it closes after `grace_all_done_seconds` (6 s).
- **GONE**: the log shrinks away / the rock shatters to rubble / the patch empties, for everyone. `GameState.world.nodes[id] = respawn minute`.
- **Respawn** (game minutes): birch 1440, oak 1800, maple 2160, elder 2880, starwood 4320; stone/copper/iron/gold 1440, crystal 2160,
  starstone 2880; forage next 6am (moonpetal 2 days). Host checks every `respawn_check_minutes`; a node only regrows (elastic grow-in)
  when no player is within its radius + `respawn_clearance` (1.2 m).
- Only spawned forage patches are `interactable` (E or left click picks). Trees and rocks have NO prompt since SPEC v21 (see below);
  World's scenery trees have no prompt either. Gatherable trees/rocks within 16 m of you show a faint golden glint.

## Left-click tool use with real hits (SPEC v21) — `gather_swing.gd` (node "GatherSwing" under Resources, no class_name)
- Left click with an axe, pickaxe or net selected ALWAYS swings (player.gd `_do_interact(true)` emits `Events.use_item`, skipping any
  prompt focus); holding the button keeps swinging. E stays for talking, doors, stations, forage. Rods belong to Fishing (SPEC v23).
- On the clip's contact frame (`Player.tool_impact`) the tool's arc (`TUNING[kind].reach/arc/slack`) is tested against each node's
  real footprint (`strike_zone`: trunk/rock radius; felled logs / broken rocks in their harvest window are struck at their remains).
  Hit: `ResourceNode.tool_hit(player)` (same outcome as before: damage, weak-tool hint, or your grace share). Miss: a soft whoosh,
  `Player.mark_whiff()` (no hit-stop, no camera kick), no VFX, no damage, no bar. Nets: `BugSpawner.in_sweep` (55 deg half-angle,
  ground to 2.6 m) must contain the bug on the contact frame.
- Aim assist: a node within `assist_cone_deg` (34 deg) and reach + 0.9 m makes the body turn toward it over the wind-up with the
  normal smoothed, rate-limited turn (never a snap, never long range). Contact uses where the body really faces at impact.
- Co-op: the client's contact decides the swing; the host checks the swinger is within footprint + max reach + 1.5 m (latency
  tolerance, `HIT_REACH_TOLERANCE`) in `_host_hit` / `_host_grace_harvest`, then emits `hit_confirmed(node_id, peer_id, hit_pos)`
  (host only, once per accepted damaging hit).

## Gathering feel (DESIGN v14) — numbers in `node_defs.gd` `TUNING`
- **Health bar** (`node_health_bar.gd`): appears over the node on a hit, the removed chunk flashes white then drains, tick marks show
  the hits you still need with YOUR tool, fades `bar_hold_seconds` (3 s) after the last hit. One shared value per node: the host's
  `apply_hit(id, frac, peer)` drives `ResourceNode.hp_changed(frac)` on every peer.
- **Too-weak tool**: if you hold a tool of the right kind but below the node's tier (or lack the level), you may still swing:
  dull thunk, one small chip, the bar shakes and shows "Needs Copper Axe (Woodcutting 3)", no damage. With no tool at all: toast as before.
- **Trees** (`node_tree.gd`): chips fly back at the chopper, 2–3 cm trunk jolt, short canopy shiver, a pale notch grows on the chopped
  side at stump height. Final hit: lean (`fell_lean_seconds`), accelerating fall hinged at the cut (`fell_fall_seconds`), the stump stays
  (the falling trunk uses a copy of the mesh with everything below the cut flattened), thud with dust and leaves, then the lookdev
  `<species>_fallen.glb` log lies there for the harvest window. No wobble, no bounce.
- **Rocks** (`node_rock.gd`): sparks and chips from the strike point, cracks spread from it in `crack_stages` (overlay shader, works in
  Forward+ and Compatibility; ore colour glows inside), chunks split off at 2/3 and 1/3, the last hit bursts the rock into tumbling
  chunks and leaves the `_depleted.glb` rubble with glinting ore nuggets for the harvest window. The rock never shrinks.
- **Forage** (`node_forage.gd`): the plant bends toward the hand, snaps (leaves/petals), springs back upright, then looks picked.
- Helpers in `fx.gd`: `burst(..., dir, spread)`, `jolt(node, offset)`, `shiver(node)`, `kick_near(pos)`.

## Rare finds + storage items (DESIGN v7.3) — tables in `node_defs.gd` `RARE`
Each harvesting player rolls independently (contributors on fell/break and each grace-window share), in `ResourceNode.grant_rewards()`.
chance = base × (1 + 0.04·(level−1)) × (1 + 0.25·tool tiers above the node), capped at 35%. Hit → "Rare find! X" golden pop + sparkle + toast.
| node | finds (base chance) |
|---|---|
| birch | bird_nest 4% |
| oak | bird_nest 3%, golden_acorn 2.5%, amber 1.5% |
| maple | maple_sugar 3%, amber 2% |
| elder | heartwood_knot 2.5%, amber 2% |
| starwood | star_sap 2.5%, heartwood_knot 1% |
| stone / copper | garnet 3% / 4% |
| iron | jade 3.5%, garnet 2% |
| gold | amethyst 3%, jade 2% |
| crystal | topaz 3%, amethyst 2% |
| starstone | sapphire 2.5%, starheart 0.6%, topaz 2% |
Sell: garnet 60, jade 110, amethyst 180, topaz 300, sapphire 480, starheart 900; bird's nest 40, amber 90, golden acorn 140,
maple sugar 160, heartwood knot 280, star sap 450. Gems are category `gem`, tree finds `curio` (matching Farm's display categories).
Chests `chest`/`_sturdy`/`_ironbound`/`_grand`/`_starlight` (capacity 40/80/150/250/400 slots) and displays
`bug_terrarium|aquarium|gem_cabinet|curio_shelf` (+`_t2`, `_t3`: 24/48/96 kinds) are items + workbench recipes with Farm's catalogue costs/levels.

## Networking
Host-authoritative: `send_hit` → host `request_hit` → damage per node (heals after 30 s idle) → `apply_hit` (others' juice) /
`apply_deplete(id, grace_until, contributors, finisher)`. Grace shares: `send_grace_harvest` → `request_grace_harvest` → `apply_grace_take(id, peer)`.
Host closes windows → `apply_despawn(id, respawn_minute)`; later `apply_respawn(id)`. All broadcasts are `call_local`; each peer grants itself
(inventories are client-owned). `node_grace` + `nodes` are in the saved world and the late-join snapshot.
Offline (OfflineMultiplayerPeer) calls are made locally. Bugs/fishing are per-client, so no double rewards.

## Tests
- `tools/godot.sh --headless res://tests/gameplay_logic_test.tscn` — 991 checks: items, tiers, shop, locks, recipes value-add, crafting gates, buffs, fishing table, grace window/shares/despawn/respawn timers/player-blocking/snapshot.
- `tools/godot.sh --shot /tmp/g.png 4 --script=res://tests/gameplay_steps.gd --only=village|tree|rock|forage|bugs|eat` — screenshot tour (`/tmp/g_*.png`).
  `tests/gameplay_fallback.gd` adds a test-only player/ground only when the real ones are missing.

- `tools/godot.sh --headless res://tests/skillfeel_logic_test.tscn` — DESIGN v14: damage maths, bar behaviour, weak tool, cracks, catch showcase flow.
- `tests/skillfeel_lab.tscn` (Forward+, `--fixed-fps 30`, see the header of `tests/skillfeel_lab.gd`) — contact sheets of a chop, a mine and a catch.

## Known gaps
- Tree/rock species use KayKit / assets/custom/nodes fallbacks until Look-dev's species models land.
- Fishing moved entirely to src/fishing (Fishing team); I only define rod tiers + spawn no fish spots.
- Event recipes beyond starsteel smelting need output item ids from the Events team.
