# Events (src/events) — random world events

Host-driven, replicated world events that make the valley feel alive.

**SPEC v16 (P38, 23 Dec): events are discovered, not announced.** No banner, no top-of-screen pill, no minimap pin,
no start toast. An event chimes where it happens (positional, ~70 m) and its own lights/VFX show at a distance; players
find it and call it out by map grid cell ("Starfall Shower in grid DJ", world map on M, `/where` in chat). A tip toast
shows only to a player the first time they join in; the end note only to players who took part. `event_hud.gd` is inert
(`ANNOUNCE := false`) and stays only as the CanvasLayer the merchant panel lives on.
**SPEC v17:** no in-game day counts drive content: Lantern Night's "festival day" is a real Saturday (UTC); there is no
"day 1" bonus: every character's first visit to a world gets one event ~20 game minutes after arriving
(`_welcome_newcomers`, `GameState.world.events.welcomed`). Real-life seasons: `season_calendar.gd`.
(Old text below kept for reference:) announced with a banner + chime,

## Walkable dry ground (playtest P24)
Wisp Chase led the owner into the lake. Every event spot, pickup and path point now goes through `event_fx.gd`:
`is_dry(x, z, margin)` (3 m of dry ground all round, ground ≥ 0.3 m above the water), `is_steep`, `is_blocked` (World scenery),
`is_walkable`, `segment_walkable(a, b)`, `safe_point(p)` (nearest walkable point: spiral, then back towards the village),
`find_land()` (never returns water any more) and `walk_path(rng, start, dest, hops)` (every leg walkable; stops short of the goal
rather than cross water). They use World's `is_dry` / `is_walkable` when the Water team adds them. `EventManager` moves any land
event that would start on bad ground (`golden_shoal` belongs on water; `giant_crop`, `lantern_night`, `merchant` use fixed spots).
Test: `tools/godot.sh --headless res://tests/events_ground_test.tscn` rolls each of the 11 events 40 times in the real world.
tracked with a pill at the top of the HUD (distance + arrow) and a minimap pin, and paying out tiered
materials and event-only treasures. More players = better rewards.

## Files
| file | what |
|---|---|
| `event_manager.gd` | Node **"Events"** under WorldRoot (not the `Events` signal-bus autoload). Scheduler, replication, rewards. |
| `event_defs.gd` | Event catalogue (timing, weights, radius), co-op multiplier, event-only items (+ runtime registration fallback), id aliases. |
| `event_base.gd` | Base class for event nodes: replicated `data`, `request()`→`host_request()`, `fx()`, `complete()`, `grant()`, swing helper. |
| `event_fx.gd` | Procedural VFX/SFX toolkit (glows, crystals, sparkles, trails, bubbles, beacons, synth chime/bark/thud), safe hooks into other teams (Story, Audio, NPCs, Weather, Fishing, Lookdev). |
| `event_hud.gd` | Banner + tracker pills (lives in the UI's `top_center` slot); minimap waypoints `event_<uid>`. |
| `ev_*.gd` | One script per event. `ev_bar.gd` floating progress bar, `ev_interact.gd` generic interactable, `ev_merchant_panel.gd` shop window. |

## Public API (`get_node("/root/Main/WorldRoot/Events")`, group `event_manager`)
- `signal event_started(id)`, `signal event_ended(id, participants: Array[String])`,
  `signal event_attended(id)` / `event_participated(id)` (local player took part — Quests' `attend_event`).
- `active_events() -> Array[{id, uid, name, pos, ends_at, done, color, icon}]`, `is_active(id)`, `get_event_position(id)`.
- `force_event(id)` / `start_event(id)` (host) → uid or "". `end_event(id_or_uid)` (host). `plan_today()`.
- State: `GameState.world["events"] = {active: {uid: state}, plan: [{id, at, started}], plan_day, last: {id: day}, next_uid, rain_day, bought, giant}`.
  Late joiners and loaded saves rebuild active events from it (expired ones are dropped on load).

## Networking
Host rolls the plan and starts events (`_rpc_start` with the full state dict, call_local). All changes go through
`host_set_data` → `_rpc_data` → `node.on_data(key, value)` on every peer. Clients ask with `request(action, args)` →
`_rpc_request` → `host_request(peer, ...)`. Grants are sent to the receiving peer and applied client-side
(inventories are client-owned). Participation: host polls players within the event radius every second, plus anyone
who sends a request.

## Timing
1 game minute = 1 real second. Each in-game day the host plans 2–4 events (a newcomer's first visit adds one soon after they arrive):
slots dawn 5–7, morning 7:30–11, afternoon 11:30–16, evening 16:30–19:30, night 20:30–01:30, with per-event cooldowns.
Lantern Night is guaranteed on real-world Saturdays (UTC). Rainbow Bloom also triggers when Weather goes from rain/storm to clear
(or "rainbow") between 6:00 and 17:00. Rewards scale with `coop_mult(n) = 1 + 0.35·(n−1)` (cap 8 players).

## Events
| id | name | when / length | what you do | rewards (per helper; × co-op) |
|---|---|---|---|---|
| `starfall` | Starfall Shower | night, 150 min | shooting stars streak overhead; 6+2/player starstones crash down over time — mine them (pickaxe, 3 hits). Forces clear weather. | per stone: 1–2 Starstone Shard, 2–4 Stardust, Mining XP. End: Stardust ×mult, Starsteel Ore with 2+ |
| `grand_oak` | The Grand Old Oak | morning/afternoon, 180 min | a glowing ancient oak rises at Whisperwood's edge; chop together (any axe; HP scales with players); it topples with a big finale | Elder Log every 4 hits. End: Elder Logs ×mult, 1–2 Starwood, Elder Acorn (co-op or 25%) |
| `golden_shoal` | Golden Shoal | dawn/morning/evening, 120 min | golden bubbling shoal with leaping fish in Glimmerwater Lake — uses Fishing's `spawn_special_pool` (tier bonus +2), fallback own cast/bite/reel | fish (higher tiers) + Golden Scales. End: Golden Scales ×mult, Sunscale with 3+ |
| `wisp_chase` | Wisp Chase | afternoon/evening/night, 120 min | a giggling wisp hops away whenever you get close (7 hops) toward a `secret_*` place, then dives into the ground revealing a Wisp Cache | cache (once each): coins, Stardust, a random treasure, Bottled Wisplight (chance rises with friends) |
| `merchant` | The Wandering Wagon | morning, 480 min | Madame Saffi's painted wagon + striped stall in the plaza; 8 rotating rare goods (seeds, bait, blueprints, materials, decor) | 5% discount per extra visitor (max 25%) |
| `rainbow_bloom` | Rainbow Bloom | after rain / morning-afternoon, 150 min | rainbow over Honeyhill Meadow (skipped if Weather's own rainbow shows), 14 glowing rainbow flowers, butterflies | per flower: Rainbow Petals, 22% Rainbow Rose. End: petals ×mult, Rose with 2+ |
| `lantern_night` | Lantern Night | every 7th evening, 300 min | plaza strung with fairy lights + paper lanterns, sky lanterns drifting up, villagers gather; release a lantern with a wish, Gift Exchange basket | gift: Lantern Charm + 1–4 goodies + coins ×mult. End: Lantern Charm(s), Sky Lantern, coins ×mult |
| `giant_crop` | Giant Crop | dawn, 360 min | a planted crop on a farm becomes giant; heave it out together; pops in a fountain of produce | crop ×8·mult, 3 seeds, Prize Ribbon (owner, or everyone in co-op) |
| `ore_surge` | Ore Vein Surge | morning/afternoon, 150 min | the quarry rumbles, glowing fissures crack the ground, 5–8 rich veins heave up (iron/gold/crystal + a Starstone Heart) | per vein: ores/crystal/starstone. End: Gold Ore ×mult, Crystal |
| `mushroom_ring` | Fairy Ring | evening/night, 150 min | ring of glowing mushrooms + fairies; dance inside — simultaneous dancers fill the magic much faster; pickable Glowcaps | Glowcaps. Blessing: Fairy Dust (2 with 3+), Glowcaps ×mult |
| `lost_pet` | Lost Pup | morning–evening, 180 min | Biscuit (Pip's dog) hides 40–65 m out; follow the barks (tracker shows a search area), carry him home to Pip | coins ×mult, Little Silver Bell (carrier, or all in co-op), +60 friendship with Pip |

Aliases: `lost_kitten`, `shooting_stars`, `wandering_merchant`, `fairy_ring`, `wishing_lanterns`, `golden_tree`, `crystal_bloom`.

## Cross-team hooks used (all optional, checked at runtime)
Story `event_flavour(id)` (banner/end text, merchant lines, tips) · Audio `stinger("event_announce")`, `music("festival")` ·
NPCs `gather/release/say/get_npc/add_friendship` · Weather `weather_changed`, `force_weather`, `rainbow_visible` ·
Fishing `spawn_special_pool/remove_pool/get_pools`, `fish_landed`, `pool_removed` · HUD `add_widget("top_center")`, `minimap.set_waypoint` ·
World `get_marker/markers/height_at/is_water` · Player `play_tool_swing`+`tool_impact` (else `play_action`) · Lookdev `toon_material/apply`.
Markers read: `starfall_field, grand_oak_glade, golden_shoal, caravan_spot, meadow_hill, lantern_gathering, great_hearth, plaza_centre,
quarry_floor, fairy_glade, pet_hide_1..4, home_pip, observatory, secret_*`.

## Testing
- Isolated lab (works even if other parts are broken): `tests/events_lab.tscn` + `tests/events_steps.gd`
  `flock -s /tmp/hearthvale_godot.lock xvfb-run -a -s "-screen 0 1600x900x24" /home/claude/tools/godot --audio-driver Dummy --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 res://tests/events_lab.tscn -- --ev=all --out=/tmp/ev --act=1`
  (`--ev=none` just load-checks every script).
- In the full game: `tools/godot.sh --shot /tmp/ev_end.png 6 --script=res://tests/events_steps.gd --ev=all --act=1`.

## Known gaps
- Event-only items have no icons yet (Art asked) and fall back to the UI's initials tile; Gameplay asked to adopt them into item_data.
- Merchant uses our own panel until the UI supports `merchant_shop`. Giant Crop leaves the small crop under the giant until Farm adds `giant_crop_done`.
- Fallback villager models (KayKit) are used for Saffi and for Pip only when the NPC/CharArt models aren't present.
- Lab screenshots don't have real water/terrain; Golden Shoal was only checked on the lab ground.
