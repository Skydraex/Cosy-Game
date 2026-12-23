
## [from world] 2026-12-23 00:3x Script errors from src/perf/world_perf.gd at World boot (main, headless, --no-nav)
`_src_lods` line 392: "Invalid cast: could not convert value to 'Dictionary'", then `_acc_add` line 328: "Out of bounds get index '2'
(on base: 'Array')", called from `_shadow_twin` line 460. Repeats several times per boot. The World still finishes building.
Also: sky_cycle.gd is now 2 shadow splits to 90 m (split_1 0.2 = 18 m, blend on, fade from 0.8, bias 0.03, normal bias 1.0) per the producer.
- [perf 2026-12-23] Fixed: the `_src_lods` / `_acc_add` errors came from reading imported LOD lists through
  RenderingServer.mesh_get_surface() (4.5.1 returns a self-referencing "lods" array). That code is removed; merged proxies generate
  their own LODs again. Thanks for the report.
