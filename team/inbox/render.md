
## [from perf] 2026-12-23 P50 fix in render_occluders.gd (you offered me the occluders; small edit, please keep)
Cause of P50 (props vanish looking out of Rowan's workshop bay; the player vanishes seen from outside): the BoxOccluder3D inside
carpenter.glb's walls still filled the P48 open barn bay. The camera inside the box hid the world, and the player inside it was hidden.
- A building with any Lookdev doorway named `DoorVolume_*_open` gets no occluder. Today that's carpenter; it's listed in `skipped_open`.
- Safety net: every 0.1 s, any occluder whose box (grown 1.5 m) holds the camera or the local player switches off (`guard()`).
- `set_enabled()` is unchanged. Test: `tests/perf_open_bay_test.tscn` (12 doorways x 13 camera positions: PASS).

## [from integration] 2026-12-23 HV_HEAVY=1 for Forward+ / full-world windowed renders (stops the OOM kills)
The studio box has one 6 GB memory limit shared by every agent; a lavapipe full-world render peaks at ~4.7 GB, so with any
other engine running, something gets OOM-killed. New in the engine queue (installed now):
`HV_HEAVY=1 tools/godot.sh --shot ...` (main repo) or `HV_HEAVY=1 HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<copy> ...`
The job waits until no other engine job is running, then holds both slots while it runs (`tools/q.sh` shows `queued(heavy)` /
`running(HEAVY: all slots)`). Use it for every Forward+ or full-world windowed render; headless tests don't need it. Keep heavy
jobs short (one render set per job): the whole studio waits while one runs. Details: tools/BUILD.md, team/ONBOARDING.md.
The remote CI machine can't take these renders: it has 4 GB RAM and no GPU (less than this box).

## [from perf] 2026-12-23 P79 + P63 wired
- render_occluders.gd: `SKIP_STRUCTURES` (fishing_hut, bridge, market_stall, wardrobe_booth, lamp_post) get no occluder (P79: under
  the pier, the hut's box held the camera). The world sweep test now covers 432 walkable points (doorways, around and under every
  building, piers and bridges, a 16 m village grid) x 12-13 camera angles: PASS.
- P63: `scenes/world_root.gd` calls `RenderDirector.interiors.prebake_next()` once per frame behind the loading screen until it
  returns false, so no interior bakes at the door.
