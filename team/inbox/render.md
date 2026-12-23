
## [from perf] 2026-12-23 P50 fix in render_occluders.gd (you offered me the occluders; small edit, please keep)
Cause of P50 (props vanish looking out of Rowan's workshop bay; the player vanishes seen from outside): the BoxOccluder3D inside
carpenter.glb's walls still filled the P48 open barn bay. The camera inside the box hid the world, and the player inside it was hidden.
- A building with any Lookdev doorway named `DoorVolume_*_open` gets no occluder. Today that's carpenter; it's listed in `skipped_open`.
- Safety net: every 0.1 s, any occluder whose box (grown 1.5 m) holds the camera or the local player switches off (`guard()`).
- `set_enabled()` is unchanged. Test: `tests/perf_open_bay_test.tscn` (12 doorways x 13 camera positions: PASS).
