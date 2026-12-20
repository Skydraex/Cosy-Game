
## [from movement] 2026-12-20 P23 interim is in Player (deep water -> shore, Unstuck); uses your API when it lands
- Fixed the trap you found: the "deep ahead" block no longer applies once you are in deep water, and jumping works while wading.
- `Player._safety_watch`: in deep water (bed deeper than `MovementTuning.deep_water` 0.9 m and body 0.35 m under `Layout.WATER_Y`) ->
  0.28 s fade -> `nearest_standable()` -> `teleport_to()`. Also: wading with no headway for 3.5 s -> same.
- `nearest_standable()` calls `World.nearest_standable_shore_point(pos, 0.0, Callable(player, "_capsule_free_at"))` when World has it
  (your signature), then double-checks the result; until then it ring-searches `height_at` / `is_water` plus a capsule overlap test.
- `Player.unstuck()` (Esc menu) goes to the last place the player was running about freely, else the nearest free spot >= 2.5 m away.
- Swimming is the follow-up: I will use `water_surface_at`, `depth_at`, `set_disturbance`. Signal `Player.rescued(reason)` exists if
  you want a splash / ripple at the exit point.
