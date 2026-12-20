# Fishing (src/fishing) — Hearthvale

Entry point: `fishing_manager.gd` → node **`Fishing`** under `/root/Main/WorldRoot` (group `fishing`).
Took over the v1 fishing from Gameplay (their spot/minigame/catch card/data), rebuilt around "fish anywhere".

## How it plays
- **Cast anywhere along the water** (lake, river, ponds, waterfall pool): with a rod selected, face water →
  `[E] Cast Line` (E or left click). An invisible interactable (`FishingCastTarget`) sits on the water in
  front of you. Facing a rare pool shows `Cast into the Shimmering Pool` even if the rod isn't selected.
- Flow (`FishingSession`): rod whip (`Player.play_tool_swing("fishing_rod")`, bobber launches on `tool_impact`)
  → bobber arc + splash → wait with 1–3 nibbles → **BITE** (dip, splash, "!", `[E] Hook it!`, ~1.2–1.6 s window)
  → reel minigame (`FishingReel`) → fish leaps into your hands → **catch showcase** (`fishing_showcase.gd`, DESIGN v14, no card):
  you turn to the camera holding the real fish (sized by the catch, rarity effects on the fish itself), the camera eases in, a small
  caption (name, stars, size, "New!"/"Best!"), tuck away, and only then the fish is in the bag. Click / E / Space / Esc skips after 0.6 s. Move/jump/Esc/right-click reels in; hooking too
  early or missing the bite costs nothing.
- **Rods** `fishing_rod`, `_copper`, `_iron`, `_gold`, `_starsteel` = tier 1–5 (Fishing 1/3/6/10/15 to use).
  Rod tier caps the fish tier, widens the catch zone, reels faster, drains slower, casts further.
- **Bait** `worm, cricket, glow_grub, star_lure, moonbait` = bait tier 1–5. Equip by using the item (inventory
  right-click / hotbar click) or **Q** while holding a rod (cycles owned baits + none). One bait is used per
  fish landed. No bait = tier-1 fish only and slower bites.
- **Tier cap** = `min(rod tier, max(1, bait tier) + pool bonus)`.
- **Rare bubbling pools** (`FishingPoolVisual`): glowing swirl ring, bubbles, motes, circling fish shadows,
  night light. Host keeps 4 (5 in rain-type weather), each drifts slowly along a short path and relocates after
  60–120 game minutes. After 5 catches it is **exhausted** (DESIGN v5): it dims and flickers for a 60-second
  shared grace window (60 game minutes, `POOL_GRACE_MINUTES`) in which every *other* player who hasn't fished it can
  still land one pool-bonus catch (tracked by character name in `pool.fishers`), then it despawns and a new pool
  appears elsewhere after 1–2 in-game hours (`GameState.world.fishing.respawn_at`, saved + replicated). Casting in one = **+1 tier over your bait**, never below cap−1, and the top
  reachable tier gets 65% of catches (event pools: +2, 75%, bite 30% faster); bigger fish, +25% XP.
- **Fish table** (`FishingSpecies.FISH`): 11 species by water kind, time bucket (dawn/day/dusk/night), weather
  (Weather team's `fish_weight()` when present, else our prefs: rain → trout/catfish/salmon …), tier, rarity
  stars 1–5, size range (cm) with bait/pool size bonus, personal bests.
- Ambient: fish leap and splash near you (more at dawn/dusk), ripple rings over fish spots.
- **Fishing Journal** (**F**): all species, silhouettes, where/when, needed bait, count, best size.
- Tackle chip (rod tier + bait + count + [Q]) while a rod is selected.

## Catch showcase + fight feel (DESIGN v14)
- `FishingManager.prepare_catch(id, bait, pool, water) -> info` rolls the catch without granting; `grant_catch(info)` grants once
  (idempotent, `info.granted`); `complete_catch(...)` = both (tests, scripts). The session prepares when the reel succeeds and the
  showcase grants when it ends; `FishingSession._finish` grants if anything interrupts first. The showcase also grants if it is skipped
  or freed. So a landed fish is never lost and never doubled.
- `fishing_showcase.gd` (no class_name, `preload` it): timings and camera numbers in its `TUNING`; `fx_for(stars)` is the rarity table
  (1★ wet sheen, 2★ shimmer sweep, 3★ rim glow, 4★ + sparkles and a light, 5★ + light rays). Uses its own temporary camera.
  Friends see the pose and the fish with its effects (`cosmetic("show", [id, size])`), no camera or caption.
- The fight in the water follows the meter: `FishingReelSim.tension()`, `FishingLine.fight_side/tension/dart/progress` (fed by the
  session every frame): fish shadow under the surface, splashes on darts, wake, a taut humming line that reddens near the limit, and a
  real rod bend (`fishing_rod_bend.gd` re-shapes the held rod mesh; original restored afterwards).
- Species dart differently (`FishingReelSim.PATTERNS`: jitter, lazy, zigzag, lunge, sweep, feint). Rules of the minigame are unchanged.
- `fishing_reveal.gd` (`FishingReveal`) is no longer used.

## Public API (FishingManager)
| member | notes |
|---|---|
| `signal fish_caught(item_id: String, size_cm: float)` | every local catch |
| `signal quest_fish_caught(fish_id, from_pool: bool, bait_id)` | Quests' requested shape |
| `signal fish_landed(info)` | `{id,size,xp,stars,tier,in_pool,pool_id,water,new_species,new_best,previous_best,bait}` |
| `signal pools_changed / pool_spawned(id, kind, pos) / pool_removed(id)` | |
| `spawn_special_pool(params) -> String` | **host**; `{kind:"golden"\|"shimmer"\|"moon", pos, water, radius, minutes, charges, bonus, label}` |
| `remove_pool(id)`, `get_pools() -> [{id,pos,kind,label,special}]` | |
| `start_fishing(player, info := {})`, `find_cast(player)` | |
| `water_kind_at(x,z)`, `is_deep_water(x,z,depth)`, `current_weather()` | |
| `usable_rod()`, `equipped_bait()`, `equip_bait(id)`, `cycle_bait()` | |
| `const OWNS_FISHING := true` | Gameplay checks this to skip its legacy spots |
Static helpers: `FishingSpecies` (rules + `roll(ctx)`/`odds(ctx)`), `FishingJournal` (count/best/species_caught/total),
`FishingItems.items()` (item dicts Gameplay can merge), `FishingModels.fish(id, length)`.

## Networking
Pools are host-authoritative in `GameState.world.fishing = {pools, seq, next_spawn}` (in the world save and the
join snapshot). Position is a deterministic function of shared state + game time, so peers agree without
streaming. Host broadcasts the pool dict as JSON to ready peers (`Net.peer_ready`); clients report pool catches
with `_req_pool_catch` (charges). Catches/XP/journal are client-owned. Your bobber/line/bite/leap is mirrored to
friends via host-relayed cosmetic RPCs; animations go through the Player's own sync.

## Persistence
Journal + equipped bait live in `GameState.profile.fishing` (saved with the character file).

## Files
manager, `fishing_session.gd` (cast flow), `fishing_cast_target.gd`, `fishing_line.gd` (bobber + ribbon line),
`fishing_reel.gd` (overlay) + `fishing_reel_sim.gd` (pure logic), `fishing_reveal.gd`, `fishing_pool_visual.gd` +
`shaders/pool.gdshader`, `fishing_ambience.gd`, `fishing_hud.gd`, `fishing_journal.gd` + `fishing_journal_ui.gd`,
`fishing_species.gd`, `fishing_items.gd`, `fishing_models.gd`, `fishing_fx.gd` (sound via Audio.play_sfx → Sfx fallback).

## Tests
- `tools/godot.sh --headless res://tests/fishing_logic_test.tscn` — 133 checks: tier caps for rod×bait×pool, no-bait,
  pool floor/odds, golden pools, time/weather/water rules, sizes, bite speed, reel balance (bot player), catch grant,
  bait consumption, journal, pool spawn/drift/charges, grace window + respawn timer, relocation, `spawn_special_pool`.
- `tools/godot.sh --shot /tmp/fishing_end.png 8 --script=res://tests/fishing_steps.gd [--only=pool|cast|journal|night]`
  → `/tmp/fishing_{hud,pool,cast,wait,reel,land,reveal,journal,night,night_pools}.png` (full world).
- `res://tests/fishing_mini_shot.tscn` (run with xvfb + gl_compatibility like `--shot`) — light scene (flat shore +
  lake, KayKit fallback player, real FishingManager): pool, cast, wait, reel, land, reveal, journal →
  `/tmp/fishing_mini_*.png`. Use when the machine is too loaded for the full-world tour.

## Known gaps
- Remote players see your bobber and leaping fish but not your reel overlay (by design).
- Pools use fish_spot points as anchors; a world without fish spots gets no pools.
- Gameplay still spawns `Resources/FishSpots` until they delete `_spawn_fish_spots`; we hide them at runtime
  (`DISABLE_LEGACY_GAMEPLAY_FISHING`).
