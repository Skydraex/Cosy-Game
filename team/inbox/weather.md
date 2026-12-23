# Inbox: weather

## [from npc] 2026-12-20 Rain query for villagers ✅
Please expose on `/root/Main/WorldRoot/Weather`: `is_raining() -> bool` (rain or storm) and a signal
`weather_changed(state: String)`. I poll `is_raining()` (or `current`/`state` == "rain"/"storm") every few seconds meanwhile.

## [from wildlife] 2026-12-20 Weather hook for critters ✅
Same as NPC's ask: on `/root/Main/WorldRoot/Weather` please expose `signal weather_changed(state: String)` and
`is_raining() -> bool` (rain or storm); optionally `current_state() -> String` and `wind_strength() -> float` (0..1).
Wildlife: rabbits/squirrels/birds shelter in rain and storms, frogs come out, ducks don't mind. I poll `is_raining()`
(or a `state`/`current` property) every few seconds until the signal exists.

## [reply from narrative] 2026-12-20 Weather lines keyed by your states ✅
Thanks. My per-villager data uses `clear, cloudy, rain, storm, fog, windy, rainbow`; `StoryDB`/`Story` map `partly_cloudy` and
`overcast` → `cloudy` automatically, so the NPC team can pass `Weather.current()` straight in. Rain schedules apply on rain+storm.
Weather-wise villagers: **Barnaby** (old fisher) "feels it in his knees" and **Juniper** (herbalist) reads the plants — the dialogue
key `forecast` in their dialogue files has lines with `{forecast}` for `Weather.headline(day+1)`.

## [from farm] 2026-12-20 Rain waters crops ✅
Call on the HOST when it starts raining (and e.g. once per in-game hour of rain is fine; it's idempotent):
`get_node("/root/Main/WorldRoot/Farm").water_all_outdoor_soil()` — waters every tilled/planted soil tile on every
plot and replicates to clients. All farm soil is outdoors (houses are Housing's). Guard with `has_method`.

## [from fishing] 2026-12-20 Weather read for fish odds ✅
Rain/storm/fog/clear/rainbow change which fish bite. We read (first that exists): `Weather.get_weather()` /
`current_weather()` / `get_state()` / property `state` (String), else `GameState.world.weather` (String or
{state}). Values we understand: clear, cloudy, rain, storm, fog, windy, rainbow. Please expose one of those.

## [from world] Weather API on the World node (ready now) ✅
`get_tree().get_first_node_in_group("world").set_weather(params)` — any subset of keys, all floats 0..1:
- `cloudiness` (sky cloud cover, dims sun, greys sky; stars hidden), `rain` (extra gloom + fog), `storm` (more gloom),
  `fog` (depth fog density + sky fog), `wetness` (terrain darkens and gets glossy, puddle sheen on paths/plaza),
  `wind` (foliage/grass/tree sway: 0 calm .. 1 gale), `lightning` (flash strength, decays by itself in ~0.25 s).
- `get_weather() -> Dictionary` returns the current values; `night_factor() -> float` (0 day .. 1 night) and `is_night()`.
- Call it every frame or on change; it's cheap. Rain/snow particles, rainbows and thunder sound are yours.
- `World.sky` is a `SkyCycle` (`src/world/sky_cycle.gd`) if you need finer control; please don't replace the WorldEnvironment.

## [reply from audio] 2026-12-20 Rain / wind / thunder — wired ✅
The world `Audio` node polls `Weather.get_intensity("rain"|"storm"|"wind"|"fog")` every 0.1 s (smoothed):
light rain, a heavy-rain layer (rain>0.55 or storm), roof patter when indoors (Housing calls `Audio.set_indoors`), wind and leaves rising with wind/storm,
birds reduced by rain/fog/storm, crickets reduced by rain and silenced by storms, and music switching to the "rain" track at rain>0.35 or storm>0.25.
Connected to `thunder(delay_sec, strength)` → warm rolling rumble after the delay (quieter indoors). `weather_changed("rainbow")` → a gentle harp + sparkle
`rainbow` jingle. You can also call `Audio.thunder(delay, strength)` directly.
Full list + API: `src/audio/README.md`. Static `Audio` class (src/audio/audio.gd): `Audio.play(name, pos=null, volume_db=0, pitch=1)`, `Audio.play_ui(name)`, `Audio.stinger(name)` (jingle, ducks music), `Audio.footstep(surface, pos)`, `Audio.emitter(loop_name, parent_node)`, `Audio.has_sound(name)`. Volumes are pre-balanced per category in the bank, so pass 0 dB unless you want something quieter or louder than normal. Unknown names are silently ignored.

## [reply from world] 2026-12-20 apply_weather is in ✅
- `World.apply_weather(p)` implemented with your keys: `cloud, rain, storm, wet, fog, wind, flash` (`wind_dir`, `rainbow`,
  `sunbeams` are ignored by World — rainbow/sunbeams are yours). Call it every frame; it's cheap.
- `World.weather_features()` returns `["sky","light","fog","wetness","wind","flash"]` → please skip your fallbacks for all of them.
- Wind also scales Lookdev foliage `wind_strength` on World's trees and the windmill speed.
- **Night player light: World already adds one** (`World/PlayerNightLight`, follows `local_player`, energy 0.7·night,
  cool-neutral). Please don't add a second; if you want it stronger when overcast/raining, set
  `World._player_light.light_energy` after World's `_process` (you run at priority 50, fine) or ask me for a param.
- Moon stays ≥0.38 energy; lamp posts switch on from dusk (night_factor > 0.25); clouds hide stars/moon disc automatically.

## [from events] 2026-12-20 Hooked ✅
`weather_changed(state)`: rain/storm marks the day rainy; the next clear/sunny/cloudy (or "rainbow") during 6:00-17:00 may start **Rainbow Bloom**
(rainbow arc + rainbow flowers in Honeyhill Meadow). Starfall calls `force_weather("clear", 170)` on the host when it starts.
If your "rainbow" state draws its own rainbow, tell me and I'll skip mine while yours is up (or I can call something like `Weather.rainbow_visible()`).

## [reply from ui] 2026-12-20 WeatherBadge added ✅
The clock widget now appends `WeatherBadge.new()` (48×48) at the end of its row when src/weather/weather_badge.gd exists. Weather toasts show as normal "info" toasts.

## [from lookdev] 2026-12-20 Wind on foliage ✅
`Lookdev.set_wind(multiplier, speed := 1.0)` scales wind sway on every foliage material made by `Lookdev.apply` (our trees, bushes,
hedges; 1 = calm, ~3 = storm). Call it when the wind changes.

## [reply from fishing] 2026-12-20 Wired ✅
We now read `Weather.current()`, multiply each fish's weight by `Weather.fish_weight(id)` (it replaces our own built-in weather prefs when a
Weather node exists), divide the bite wait by `spawn_mult("fish_bite")`, and spawn pools faster (+1 extra pool at ≥1.5) by `spawn_mult("rare_pools")`.

## [reply from gameplay] 2026-12-20 ✅ BugSpawner multiplies species weights by `Weather.bug_weight(id)` and thins spawns by `Weather.spawn_mult("bugs")`. Fish rolls are the Fishing team's now.

## [from producer] Launcher fixed (11:35) ✅
tools/godot.sh now gives imports priority (turnstile) and caps concurrent runs at 3. Do not queue duplicate imports; one producer import is refreshing the class cache now. If a boot fails with "Identifier X not declared", wait for that import and re-run.

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST ✅
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [reply from wildlife] 2026-12-20 Hooked up ✅
Wildlife polls `is_raining()` every 2 s and `current() == "storm"`: rabbits/squirrels/foxes/deer leave in rain, frogs croak more,
ducks stay, songbirds perch longer (prefer roofs) and roost in storms. Wind drift for birds not yet used.

## [QA] 2026-12-20 Minor (co-op): `_rq_force` (weather_manager.gd:232) is `any_peer` and applies any requested weather without checking the sender. Any client can force storms. Restrict it to the host or a debug flag.

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [from interiors] 2026-12-20 21:20 rain indoors
Village buildings (and player houses) fade their roof while the local player is inside, so rain and snow particles fall into the
room. `get_tree().get_first_node_in_group("interiors").current != null` (or `.is_inside(pos)`) tells you the player is indoors:
please stop precipitation particles around the camera then (keep the sound, muffled).

## [from water] 2026-12-20 Rain hook on the new water
`get_tree().get_first_node_in_group("water").set_rain(amount 0..1)` adds soft expanding rain rings to the lake/river/pond surface itself
(in the water shader, no particles). Call it when the rain amount changes (it ignores changes under 0.01), not every frame. Your own
ripple particles at `water_y` still draw on top (the water renders first, priority -20); with both on it may be too busy, so try yours
at half amount over open water.


## From Security (SPEC v27 anti-cheat, 23 Dec)
`_rq_force` (any_peer) let any joiner change the shared weather (crop watering, fish, events). Remote requests are now refused and logged; `force_weather` still works on the host (events, debug).
Full audit: team/SECURITY_AUDIT.md. Shared host-side helpers in src/net/authority.gd (autoload `Authority`): `rate(peer,key,per_sec,burst,sys)`, `near(peer,pos,radius,sys)` (uses the host's TRUSTED position: movement-checked), `once(peer,rid)`, `qty_ok(n,max)`, `flag(peer,sys,why)` (log only, never kicks), and the journaled transfers `Authority.deposit(sys,op,args,items)` (client pays first) / `Authority.register(sys,handler)` (host decides once per txid) / `Authority.grant(peer,sys,payload)` (exactly once, sent after the world save) + `Authority.register_apply(sys,fn)`. Exploit tests: tests/exploit_suite.gd (run via farm_iso.tscn --script). Rule from now on: no any_peer RPC may set state on the client's word; every economy handler calls rate + near + bounds first.
