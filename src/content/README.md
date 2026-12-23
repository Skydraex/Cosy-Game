# Content Systems (src/content/)

SPEC v19 / v19.1 (compass, rare nodes, tracking tonics, rare materials) and SPEC v21 (loot rules, party).
Entry: `content_manager.gd` → node `Resources/Content` (group `content_manager`), added by Gameplay's `resource_manager._spawn_content()`.
Cross-file references use `preload` consts (`_CD`, `_CT`, …), never class_names, so a stale global class cache can't break parsing.

## Files
| file | what |
|---|---|
| `content_defs.gd` | ALL data: rare families, per-map population (`MAPS`), `TUNING`, tonics, item rows, recipes, compass colours |
| `content_manager.gd` | host-authoritative rare slots (`GameState.world.rare_nodes`), placement/respawn/pity, replication RPCs, bug/creature harvest, hunting shot hook, party RPCs + loot relay, tonic drinking, compass feed, HUD mounting |
| `content_loot.gd` | SPEC v21 loot: `roll`, `grant`, `roller`, `recipients`, hooks `on_deplete` / `on_grace_take` |
| `content_party.gd` | session party state (synced by the manager) |
| `content_tonics.gd` | local tonic buffs (real time) |
| `content_pity.gd` | local soft-pity meters + `rare_finds_*.csv` telemetry |
| `rare_tree.gd`, `rare_rock.gd` | Gameplay tree/rock + rare dressing + material in loot |
| `rare_spot.gd`, `rare_bug.gd`, `rare_creature.gd` | non-ResourceNode rares (Glimmerwing Swarm; Moonhare = hunting, PENDING) |
| `rare_look.gd` | rim glow (next_pass), motes + light, rare node defs |
| `ui_tonic_buffs.gd` | buff chips above the left end of the hotbar |
| `../ui/hud/ui_compass.gd` | the compass bar |

## Rare families (map 1)
| skill | rare | material | needs | notes |
|---|---|---|---|---|
| Woodcutting | Wishwood Tree (oak look) | Wishwood Heart 1–2 | Copper Axe, WC 4, hp 9 | + 2–3 oak logs |
| Mining | Skyglass Vein (crystal look) | Skyglass Ore 1–2 | Copper Pickaxe, M 4, hp 10 | + stone, iron ore 50% |
| Fishing | Moonscale Shoal (Fishing special pool, kind moon, r 2.4 m) | Moonscale 1–2 (first catch per player per pool) | any rod | 3 charges, +2 tiers, rare-fish table bias, finds ×1.5 |
| Bug catching | Glimmerwing Swarm | Glimmerwing Dust 1–2 | Copper Net, BC 4 | net swing (left click) within 3 m, facing it |
| Hunting | Moonhare | Silverfleece 1–2 | — | **PENDING** (disabled): data, slots, compass, near-miss hook only |

## Population + pacing (SPEC v19.1) — `ContentDefs.MAPS` / `TUNING`
- Live per family (`ContentDefs.target_live`, SPEC v31): map 1 = always 3, +1 per 15 players past 10 (100 players -> 9).
  Unused slots are dormant; a harvested slot's own timer is its replacement.
- Tonic assist (v31: a focused 15-min tonic must give >= 2 finds): while a tonic runs with < 2 finds, no find for 180 s and no rare of
  that family within 140 m, the client asks the host, which places one 90-140 m ahead of the player (60 deg cone, >= 80 m from
  everyone, 60 m family spacing), up to target + 6 live.
- After the 60 s harvest window, a replacement appears after 150–300 s at a curated spot that is ≥ 120 m from other live rares of the
  family (70 m for shoals), ≥ 80 m from every player, and not one of the family's last 4 spots. If nothing fits for 240 s the
  recent-spot rule drops; after 480 s player clearance shrinks to 50 m (never less). A family never sits at zero (floor rule:
  the earliest replacement skips its delay; if the strict rules find no spot it relaxes at once).
- Soft pity: active gathering time in a skill (XP gains, gaps ≤ 90 s) without a rare; past 15 min the host rolls each minute
  (5% per extra minute, max 60%) to place one 90–200 m from that player (never in view); 10 min cooldown.
- Telemetry: `perf_logs/rare_finds_<stamp>.csv` (`unix_time,player,family,secs_since_last_find,active_gather_s,tonic,source`).

## Tonics (stove, Cooking 3; greater: Cooking 6)
Woodsense, Oreseeker, Angler's Brew, Buzzseeker (Hunter's Draught pending): 15 min, 110 m. Greater: 20 min, 140 m.

## Loot (SPEC v21)
Every contributor / grace-window taker rolls their own. In a party, the lowest peer id among the party's contributors rolls once and
every present member (contributor, or within 40 m) gets the identical items; XP only for contributors. Copy receivers are marked
as harvested so they can't take a second share. Party: `/invite <name>`, `/accept`, `/decline`, `/leave`, `/party` (needs UI's chat hook).

## Tests
`tests/content_v19_test.gd` (via smoke_test), `tests/content_rare_sim.gd` (pacing sim, `-s`).
