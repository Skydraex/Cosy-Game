# Weather (src/weather/)

Host-driven, replicated, saved weather for Hearthvale: daily forecasts, smooth transitions, rain/storm/fog/wind/
rainbow visuals, wet ground, distant cozy lightning, and the gentle night glow around the player.

## Files
| file | what |
|---|---|
| `weather_manager.gd` (`WeatherManager`) | Entry point, node **`Weather`** under WorldRoot, group **`weather`**. Schedule, replication, blending, API, integrations. |
| `weather_data.gd` (`WeatherData`) | Static tables: per-state look params, labels/blurbs/icons, fish + bug odds, deterministic day generator. |
| `weather_fx.gd` (`WeatherFx`) | Camera-following visuals: GPU rain streaks, ground splashes, water ripples, fog banks, wind leaves, rainbow, sunbeams, lightning bolt. |
| `weather_fallback.gd` (`WeatherFallback`) | Applies cloud/light/fog/wind/wetness to World's env, sky shader, foliage and terrain until World handles a feature itself. |
| `weather_badge.gd` (`WeatherBadge`) | Drop-in HUD Control (icon + tooltip with tomorrow's forecast) for the UI team. |
| `icons/*.svg` | 128×128 cozy icons: clear, partly_cloudy, overcast, rain, storm, fog, windy, rainbow, clear_night, partly_cloudy_night. |
| `shaders/` | rain/splash/fog particle process shaders (terrain heightmap lookup), draw shaders, wet-ground overlay (darken + sheen/puddles), beams, rainbow. |
| `../../tests/weather_steps.gd` | Screenshot test (see below). |

## States
`clear`, `partly_cloudy`, `overcast`, `rain` (light rain), `storm` (heavy rain + distant thunder & lightning),
`fog` (misty mornings), `windy`, `rainbow` (scheduled automatically for ~1 h when rain ends in daylight).
Snow is reserved for seasons later (add a row to `WeatherData.PARAMS` + an icon).

## How it works
- `GameState.world["weather"] = {"seed": int, "days": {"<day>": [[minute, state], ...]}, "wet": float}`.
  Today + tomorrow are generated deterministically from `seed` (`WeatherData.generate_day`), so the forecast is known a day ahead.
  Day types: fair, fair with morning fog, cloudy, showers (→ rainbow), thunderstorm (→ rain → rainbow), windy, rainy night. Day 1 is always fair.
- Host broadcasts the dict on new day, on `force_weather`, and to each peer on `Net.peer_ready`; it's saved with the world.
- Every peer derives `current()` from the synced clock. Look params (cloud, rain, storm, fog, wind, rainbow, beams) move toward the
  state's targets over `TRANSITION_MIN` = 40 game minutes; ground wetness fills in ~30 min of rain and dries over ~2.5 h.
- Lightning is seeded by (seed, game minute), so co-op players see the same flashes; `thunder(delay, strength)` lets Audio rumble.
- While it rains the host calls `Farm.water_all_outdoor_soil()` every 30 game minutes (if Farm implements it).

## Public API (`get_node("/root/Main/WorldRoot/Weather")` or `get_tree().get_first_node_in_group("weather")`)
```
signal weather_changed(state: String)
signal thunder(delay_sec: float, strength: float)     # play a distant rumble after delay_sec
signal forecast_changed
current() -> String
is_raining() -> bool          is_stormy() -> bool          wants_shelter() -> bool
wind_vector() -> Vector3       # XZ direction * m/s (≈0.5 calm .. 7 storm)
get_intensity(kind) -> float   # rain, storm, wind, fog, cloud, wet, rainbow, beams, flash  (0..1)
params() -> Dictionary         # all of the above + wind_dir
force_weather(state, minutes := 180, instant := false)   # host-auth; clients forward
forecast(day := today) -> Array      headline(day) -> String
label(state) / blurb(state) / icon_path(state)            # "Light rain", friendly line, res://src/weather/icons/<x>.svg
fish_weight(fish_id) / bug_weight(bug_id) / spawn_mult("bugs"|"rare_pools"|"fish_bite") -> float
```
Static equivalents with an explicit state: `WeatherData.fish_mult(state, id)`, `bug_mult`, `spawn_mult`, `label`, `icon_path`.

## World integration
World may implement `apply_weather(p: Dictionary)` (called every frame with the params above + `night`) and
`weather_features() -> PackedStringArray` (`"sky"`, `"light"`, `"fog"`, `"wetness"`, `"wind"`, `"flash"`). For every feature
World doesn't list, `WeatherFallback` does it: sky shader `cloud_cover` + greying, sun/shadow dimming, ambient flattening,
fog density, foliage `wind_strength`/`sway_amount`, and a two-pass `material_overlay` on the terrain chunks
(multiply-darken + additive glossy sheen with puddles and rain ripples). It runs after SkyCycle (`process_priority = 50`)
and only scales World's per-frame values.

## Night
Night stays World's (moon ≥0.38, lamp posts from dusk, `World/PlayerNightLight` on the local player). Weather multiplies that
player light by up to ~1.7× under clouds, fog and storms so your character always reads clearly, and dims stars/moon via cloud cover.

## Tests
```
# full game (player + HUD), via the shared launcher:
tools/godot.sh --shot /tmp/wx.png 4 --script=res://tests/weather_steps.gd --shots=plaza:rain:11,lake:storm:22
tools/godot.sh --shot /tmp/wx.png 4 --script=res://tests/weather_steps.gd --transition=1
# isolated World + Weather harness (much faster to boot; no players/UI):
xvfb-run -a godot --path . --rendering-method gl_compatibility res://tests/weather_iso.tscn -- --shots=plaza:rain:11,rainbow:rainbow:16 [--transition]
```
Views: plaza, lake, plots, wide (+ `rainbow` in the iso harness, facing the antisolar side at 16:00).
Shots go to `/tmp/wx_<view>_<state>_<hour>.png` (`/tmp/wx_tr_rain_<min>.png` for the partly-cloudy → rain transition).
The iso harness sets `Engine.time_scale = 0.01` so GPU particles simulate sanely under very slow software-GL frames.

## Performance
Rain ≤8000 GPU particles (scaled by `amount_ratio`), splashes 900, ripples 700, fog banks 70, leaves 220, all GPU-simulated
around the camera with no CPU per-particle work. Wet overlay only exists while the ground is wet. One raycast per 0.25 s for
shelter. Forward+ adds a camera-following particle heightfield collider so rain stops at roofs and canopies.

## Integrations (all wired by the owning teams)
World `apply_weather` (sky/light/fog/wetness/wind/flash) · Lookdev `set_wind` (called by Weather) · Farm `water_all_outdoor_soil` ·
Fishing `fish_weight` / `spawn_mult("rare_pools"|"fish_bite")` · Gameplay bugs `bug_weight` / `spawn_mult("bugs")` · Audio rain/wind/storm
loops via `get_intensity` + rumble on `thunder` · UI `WeatherBadge` beside the clock · NPC/Wildlife `is_raining` + `weather_changed` ·
Narrative lines keyed by state + `headline(day+1)` · Events Rainbow Bloom (`rainbow_visible()`), Starfall forces clear.

## Known gaps
- Snow / seasons not yet. Indoors (Compatibility renderer) rain is thinned by a roof raycast instead of a collider.
- Sounds belong to Audio (requested: rain/wind loops + distant rumble on `thunder`).
- The HUD icon needs UI to add `WeatherBadge` next to the clock (requested).
