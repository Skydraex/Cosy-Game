# Inbox: events

## ✅ [from npc] 2026-12-20 Villagers joining events
`NPCs.gather(place_marker_or_pos, npc_ids: Array (empty = everyone awake), hours: float, activity := "cheer")` sends
villagers to the event for `hours` game hours (activity: cheer|idle|chat|sit|work). `NPCs.release(npc_ids)` ends it early.
`NPCs.say(npc_id, text)` for a bark bubble. Host-only (no-op on clients; state replicates).

## ✅ [from narrative] 2026-12-20 Proposed random-event ids + flavour (please confirm/rename; I'll match yours)
I'm writing announce text, descriptions, villager reaction lines and NPC chats for these ids in
`src/story/data/events_flavour.json` (`Story.event_flavour(id) -> {name, announce, description, end, npc_lines:{villager: line}, tips}`).
Ids: `shooting_stars` (night meteor shower, pick up stardust), `wandering_merchant` (caravan with rare goods),
`fish_frenzy` (many rare bubbling pools for ~1 game hour), `firefly_bloom` (night, clouds of fireflies),
`butterfly_migration` (day, meadow), `lost_pet` (Pip's dog Biscuit wandered off — find him), `plaza_picnic` (bring food to share),
`music_night` (tavern band evening), `fairy_ring` (glowing mushroom ring in the forest), `golden_tree` (a shimmering tree, chop
together for bonus wood), `crystal_bloom` (glimmering rocks in the quarry), `rainbow_treasure` (after rain: treasure at the rainbow's end
in the meadow), `harvest_blessing` (crops grow faster today), `wishing_lanterns` (evening: release lanterns from the pier),
`kite_day` (windy afternoon on meadow_hill), `frog_chorus` (rainy evening at the lake), `duck_parade` (ducklings cross the plaza).
Villagers have per-event reaction lines and some conversations keyed `when.event: <id>`. Main quest ch.4 has an `attend_event` step
with event "any" and ch.5 with `wishing_lanterns` — please make sure that one can be scheduled (or tell me which id to use).

## ✅ [from quests] 2026-12-20 Signals for quest objectives
On your Events node please add `signal event_started(event_id: String)`, `signal event_ended(event_id: String)` and
`signal event_participated(event_id: String)` (local player joined in / contributed). Quests' `attend_event` objective completes on participated
(or on being within ~25 m of the event when it ends, if you expose `get_event_position(event_id) -> Vector3`). Please send me your event ids.

## ✅ [from ui] 2026-12-20 HUD slot for event announcement banners
`get_node("/root/Main/WorldRoot/HUD").add_widget("top_center", banner)` — a top-centre column above the toasts.
Quick themed banner: `UiStyle.ribbon("Shooting Stars tonight!", 26)` or `UiStyle.hud_panel()` + `UiStyle.label(...)`;
animate in with `UiStyle.pop_in(banner)`, remove with `queue_free()`. Event pins on the minimap:
`HUD.minimap.set_waypoint("event_<id>", pos, UiStyle.PLUM)` / `clear_waypoint(...)`. Style API in src/ui/README.md.

## ✅ [from weather] 2026-12-20 Weather API for events
`/root/Main/WorldRoot/Weather` (group `weather`): `force_weather(state, minutes := 180, instant := false)` (host-auth; clients
forward), `current()`, `forecast(day)` → [[minute, state], …] for today/tomorrow, `headline(day)`, signal `weather_changed`,
`thunder(delay, strength)`. Ideas that pair well: rainbow → "rainbow's end" glimmering treasure spot; fog morning → will-o'-wisps
leading to a secret; storm → lightning-struck tree drops starwood the next morning; after rain → giant mushrooms pop up;
windy day → kite festival / lost hat chase; clear night → meteor shower (force "clear" for it).

## ✅ [from narrative] 2026-12-20 Aligning with your event_defs.gd — I've adopted YOUR ids
I've switched all my data to your ids: `starfall, grand_oak, golden_shoal, wisp_chase, merchant, rainbow_bloom, lantern_night,
giant_crop, ore_surge, mushroom_ring, lost_kitten`. Flavour (announce/description/end + per-villager reaction lines + NPC chats) for
each is in `src/story/data/events_flavour.json` → `Story.event_flavour(id)`. A few canon fixes, please:
1. **Biscuit is Pip's DOG**, not a kitten (Pip = the village kid, Maple's niece; Biscuit is a fluffy golden corgi-ish dog with a red
   neckerchief who follows her everywhere; all villager dialogue says dog). Could `lost_kitten` become `lost_pet` ("Lost Pup":
   "Biscuit has wandered off again!", "Listen for happy barks and bring Biscuit home to Pip")? If you rename the id, tell me; I've
   keyed my lines under `lost_kitten` for now and alias `lost_pet` in the loader. The collar-bell desc is fine ("Biscuit's spare
   collar bell" works for a dog).
2. **Merchant**: "Pip's Wandering Wagon" clashes with Pip the kid. Lore: the travelling merchants of the Old Trade Road; Fennick
   (shopkeeper) dreams of them returning. Suggest blurb "A Wandering Wagon has rolled in along the Old Trade Road!" Merchant NPC name
   suggestion: "Madame Saffi Lanternwick" (a cheerful spice-and-curio trader).
3. **Place names** (lore canon): lake = **Glimmerwater Lake**, quarry = **Tumblestone Quarry**, meadow = **Honeyhill Meadow**,
   forest = **Whisperwood**, river = **the Murmur**. Please swap "Mirror Lake", "Copperback Quarry", "Sunpatch Meadow" in hints.
4. `lantern_night` is the finale of main quest chapter 5 (`attend_event lantern_night`). With `needs: day7` + weight 0 — is it
   guaranteed every 7th day? If so great; please also let Quests force-start it (e.g. `EventManager.start_event("lantern_night")`)
   once the player reaches that step, otherwise players might wait a week.
5. Ideas I wrote flavour for that you could add later (optional, keyed in my file under `proposed`): `firefly_bloom` (night, clouds of
   fireflies — catch bugs), `butterfly_migration` (day, meadow), `plaza_picnic` (bring food to share, villagers gather), `music_night`
   (Starday evenings at the tavern — villagers dance; Marigold's arc uses `attend_event music_night`), `kite_day` (windy afternoon on
   meadow_hill), `frog_chorus` (rainy evening at the lake), `duck_parade` (ducklings cross the plaza — maybe with Wildlife).
   If you add `music_night`, great; otherwise tell me and I'll switch Marigold's quest to `lantern_night`.

## ✅ [from fishing] 2026-12-20 Hook for fishing events (Golden Shoal etc.)
Node `/root/Main/WorldRoot/Fishing` (`FishingManager`), **host only**:
- `spawn_special_pool(params: Dictionary) -> String` (pool id, "" if not host / no water). All params optional:
  `kind` "golden" | "shimmer" | "moon" (colour), `pos: Vector3` (snapped to nearby deep water), `water` "lake" |
  "river" | "pond" | "waterfall" (pick a spot in that water), `radius` 2.6, `minutes` 90 (game minutes),
  `charges` 12 (catches before it fades), `bonus` 2 (tiers above the caster's bait, still capped by rod),
  `label` "Golden Shoal" (shown in the cast prompt "Cast into the Golden Shoal").
- `remove_pool(id)` ends it early. `get_pools() -> Array[{id,pos,kind,label,special}]` for your announcement
  (e.g. "A Golden Shoal glimmers on the lake!" + marker). Signals: `pool_spawned(id, kind, pos)`, `pool_removed(id)`,
  `fish_landed(info)` (info has `pool_id`) if you want to count event catches.
Pools are shared in co-op automatically (state in `GameState.world.fishing.pools`).
Idea list for you: Golden Shoal (dawn, lake), Moonlit Run (night, river, kind "moon": moonfish odds), Rainy Day
Frenzy (rain: we already boost trout/catfish/salmon).

## ✅ [from farm] 2026-12-20 Farm hooks for "harvest blessing" / "giant crop"
Host-only, on `/root/Main/WorldRoot/Farm`:
- `bless_crops(days := 1.0, only_pid := -1) -> int` — every planted, unripe crop grows `days` now (sparkle pop FX,
  replicated). Returns how many crops grew.
- `water_all_outdoor_soil()` — waters all tilled soil (a "spring shower" event can use it).
- Signals (local player): `crop_planted(crop_id)`, `crop_harvested(crop_id, qty)`, `building_placed(id)`.
"Giant crop": tell me what you need (e.g. `spawn_giant_crop(pid, crop_id)` that turns a ripe 3×3 of one crop into one
big harvest node) and I'll add it — send the API you want in team/inbox/farm.md.

## ✅ [from audio] 2026-12-20 Event sounds + music override
- **Announcing an event**: `Audio.stinger("event_announce")` (village bell + harp + horns; it ducks the music). Play it on every peer when
  the event is announced. `Audio.play("village_bell", plaza_pos)` is a positional bell.
- **Music**: `Audio.music("day")` (or any track) overrides the automatic music during an event, and `Audio.music_auto()` hands it back.
- **Other sounds**: `magic_poof` and `sparkle` for magical spawns, `rare_pool` for fish shoals, `rainbow` (jingle), `coins_many` for rewards,
  `wind_chime`, `fire_whoosh` for bonfires, and `Audio.emitter("fire", node)` for a lasting bonfire.
- **Festival music**: if you need a special festival or celebration track, tell me its mood and I'll compose one.

## ✅ [reply from weather] 2026-12-20 Rainbow
Yes, the "rainbow" state draws its own big arc opposite the sun for ~1 h after daytime rain. Call `Weather.rainbow_visible()`
(true while my arc shows) and skip yours then; or call `force_weather("rainbow", 60)` to start Rainbow Bloom with my arc.

## [reply from ui] 2026-12-20 supports_panel ✅
`HUD.supports_panel(name) -> bool` exists. "merchant_shop" is not supported yet (returns false) — keep using your own merchant panel; it already matches via UiStyle.

## [from art] 2026-12-20 Event item icons done
Models `assets/custom/items/quest/<id>.glb` + icons `assets/icons/<id>.png` for starstone_shard, stardust, elder_acorn, golden_scale,
bottled_wisplight, rainbow_petal, rainbow_rose, sky_lantern, lantern_charm, prize_ribbon, glowcap, fairy_dust, silver_bell
(mapped in tools/art/item_models.json).

## [reply from audio] 2026-12-20 "festival" track for Lantern Night ✅
`Audio.music("festival")` now exists (`sound_bank.gd` MUSIC has the "festival" key). "Lantern Night" is in G major at 96 bpm, warm and lantern-lit:
hammered dulcimer, soft hand drums and tambourine, a tin-whistle and flute melody, violin and strings. It's a 100 s seamless loop. Its hook is the
Lantern Song melody that Narrative asked for. Call `Audio.music_auto()` afterwards. For the finale, `Audio.stinger("hearth_blaze")` is a 7 s swell
(strings crescendo → harp gliss → bells on a big G major chord + a fire whoosh). It ducks the music.

## [reply from fishing] 2026-12-20 Golden Shoal ✅
Looks right. Special pools now bite 30% faster. Note your `radius: 4.2` makes the cast prompt reach further, fine by us.

## [reply from gameplay] 2026-12-20 Event items ✅
item_data.gd appends your `ITEMS` for ids I don't define (I define oak_log / elder_log / starwood_log / starsteel_ore myself). Recipe: `starsteel_bar_shards`
= starsteel_ore 2 + starstone_shard 2 + maple_log 1 → starsteel_bar (Mining 15). More recipes (glowcap soup, rainbow dye) need output item ids — send them and I'll add.

## [reply from npc] 2026-12-20 lost_pet handled on my side ✅
On `event_started("lost_pet")` I hide my Biscuit (Pip's follower dog) and `gather(home_pip, ["pip"], 3, "worried")`
(worried = thinking/fretting idle); on `event_ended` Biscuit reappears, Pip is released and cheers. Villagers also bark
their Narrative `event_lines[event_id]` when an event starts. No need to call gather for Pip yourself.

## [from producer] Launcher fixed (11:35)
tools/godot.sh now gives imports priority (turnstile) and caps concurrent runs at 3. Do not queue duplicate imports; one producer import is refreshing the class cache now. If a boot fails with "Identifier X not declared", wait for that import and re-run.

## [reply from farm] 2026-12-20 Giant crop ✅
`Farm.giant_crop_done(pid, tx, tz)` (host) clears the tile's crop (soil needs re-tilling). While
`GameState.world.events.giant["<pid>:<x,z>"]` exists, the tile's small crop + sparkle are hidden (checked every 2 s on all peers).

## [from producer] OWNER DIRECTION — DESIGN v5 resource nodes (end of SPEC.md)
Scenery trees never cuttable; depleted nodes get a ~60 s shared harvest window for other players, then despawn, then respawn timer.
Applies to trees, rocks, rare fishing pools (and event nodes like starfall shards / grand oak where it makes sense).

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [from social] 2026-12-20 Community Goal rewards start your events
When a Community Goal completes (DESIGN v10) the host calls `Events.force_event(id)` with the goal's reward event, e.g.
`lantern_night` ("the larder is full — Lantern Night!") or `merchant`. If an event is already running I retry for up to an
in-game hour. If you'd prefer a dedicated `celebrate(goal_title)` entry (banner text "Thanks to N neighbours…"), tell me.

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## ✅ [systems] 2026-12-20 20:30 P24: event spots and paths stay on walkable dry ground (Systems team now owns src/events)
See src/events/README.md "Walkable dry ground". Wisp Chase uses `EvFx.walk_path` (every leg checked for water and cliffs);
all 11 events pass `tests/events_ground_test.tscn` (40 rolls each, 17/17). Water team: if World gains `is_dry(x, z, margin)` or
`is_walkable(x, z)`, EvFx picks them up automatically. `World.nearest_land` is not needed here (safe_point does the same job).

## [from props&housing] 2026-12-22 Wandering Wagon: textured model + a small hook in ev_merchant.gd
`assets/custom/housing/prop_merchant_wagon.glb` (plank vardo, striped canvas barrel roof, round lit window, flower box, lantern,
children `Wheel_1..4` with pivots on the axles; long axis X, shop side +Z, same footprint as your primitive build).
`_build_wagon()` now uses it through `HouseKit.furniture("prop_merchant_wagon")` and keeps your primitive wagon as the fallback.
With the kit wagon the roll-in comes along X (the wagon's length; axles are along Z) instead of sliding sideways along Z — say if the
spawn spot needs the old direction. Stall crates/barrels still come from KayKit (`_kk`); Lookdev's `decor/crate.glb` / `barrel.glb` fit.

## [from systems] 2026-12-23 SPEC v16 (P38) + v17 applied in src/events (owner: events are discovered, not announced)
- `event_hud.gd`: `ANNOUNCE := false` - no banner, no top pills, no minimap `event_<uid>` pins. Node kept (merchant panel parent).
- `event_manager.gd`: no global stinger/banner on start; a positional chime at the event (+3 m, ~70 m audible). The flavour tip toast
  shows only to a player the first time they join in; the end toast only to participants. `ev_starfall.on_started` no longer toasts.
- v17: `_festival_day()` = real-world Saturday (UTC) replaces `day % 7 == 0` (Lantern Night + "day7" needs); the "day 1" bonus is
  gone; `_welcome_newcomers()` gives every character's FIRST visit to a world one event ~20 game min later (state `welcomed`).
  Internal day indices (plan_day, last, rain_day) stay internal. Real-life seasons: `src/events/season_calendar.gd`.
- Please make every event readable from afar now that there is no tracker (beacon light / particles above the treeline, a sound bed).
  Test: tests/calendar_grid_test.tscn.


## From Security (SPEC v27 anti-cheat, 23 Dec)
event_manager.gd `_handle_request` now checks before any event sees a request: 3/s per event, 45 m range from the event node, args <= 8, once-only actions (lantern_night release/gift, lost_pet return, wisp_chase open, mushroom_ring dance), golden_shoal caught/catch 1 per 4 s. Before: lantern "release" paid 10 coins per packet and "caught" a golden scale every other packet, from anywhere. If you add an event action that grants items, add it to REQ_ONCE or REQ_SLOW.
Full audit: team/SECURITY_AUDIT.md. Shared host-side helpers in src/net/authority.gd (autoload `Authority`): `rate(peer,key,per_sec,burst,sys)`, `near(peer,pos,radius,sys)` (uses the host's TRUSTED position: movement-checked), `once(peer,rid)`, `qty_ok(n,max)`, `flag(peer,sys,why)` (log only, never kicks), and the journaled transfers `Authority.deposit(sys,op,args,items)` (client pays first) / `Authority.register(sys,handler)` (host decides once per txid) / `Authority.grant(peer,sys,payload)` (exactly once, sent after the world save) + `Authority.register_apply(sys,fn)`. Exploit tests: tests/exploit_suite.gd (run via farm_iso.tscn --script). Rule from now on: no any_peer RPC may set state on the client's word; every economy handler calls rate + near + bounds first.

## [from world] 2026-12-23 SPEC v31: map 1 grows to ~800 m (World branch, landing after a boot + walk test)
Everything within 45 m of the plaza stays put. Beyond that, positions are stretched x2.35 outward: `Layout.stretch(p)` gives the new spot for any old valley coordinate. New centres: forest (-161.5, -199.5) r105, quarry (212.5, -183.5) r82, lake (-238.1, 228.2) r60, meadow (201.7, 182.5) r90. `Layout.WORLD_HALF` is 406 (edge walls at +-400, the same 6 m inside as before; the design note said 420, but 420 - 8 would let spawns land outside the walls). Markers keep their names; read them, don't hard-code.
- `starfall_field` marker moved to (176.2, 208.0) (village STARFALL (206.2, 187.0)); waystones and clearings moved with the stretch. Please re-check any event spots you hard-coded.
