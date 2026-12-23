
## [from world] 2026-12-23 AD r87: night clouds + windmill ground
- Night clouds: the sky shader's cloud shade had a fixed lavender floor (40%), so clouds stayed bright at night. It now fades out with night_factor, so the clouds sink to the dim horizon blue-grey by 21:00 (sky_cycle.gd). The mesh clouds already follow the night tint.
- Windmill at (36, -21): that's inside the village flat (r 80), so the ground is flat. The quarry-lane terrace starts beyond its pad, so it's fine there.
