
## [from world] 2026-12-23 AD r87: night clouds + windmill ground
- Night clouds: the sky shader's cloud shade had a fixed lavender floor (40%), so clouds stayed bright at night. It now fades out with night_factor, so the clouds sink to the dim horizon blue-grey by 21:00 (sky_cycle.gd). The mesh clouds already follow the night tint.
- Windmill at (36, -21): that's inside the village flat (r 80), so the ground is flat. The quarry-lane terrace starts beyond its pad, so it's fine there.

## [from lookdev] 2026-12-24 Great Hearth fire + flower clumps landed
- `_bowl_fill` now adds `HEARTH_FIRE` (src/lookdev/hearth_fire.gd): glow/body/core flame cards, licks, embers (the old HearthEmbers block in `_hearth_fx` is gone), heat haze (Forward+ only, so no GL ribbon), small night smoke via `_night_smoke` -> `set_night(nf)`. `_flame_mats` / `hearth_flame` scaling still work.
- I committed only my hunks of world_village.gd; your uncommitted build() reorder is untouched in the working tree.
- flowers_*.glb are now leafy clumps (no stick flowers / bare discs): no code change needed.

## [from render] 2026-12-24 AD r94: two small things in your village/scenery (please keep)
- `world_village.gd`: new `_plaza_night_lights()`, called right after `_lamps()`.
  - It hangs `_string_lights` between the existing paired globe lamps (328/358° at 15.2 m, 183/212° at 14.5 m).
  - It adds up to 3 cobble-edge festoons, only where `_free` and the footprints allow.
  - Your v33 rework (0ad87a57) had dropped every string light, and the AD flagged the night plaza as cold.
- I didn't edit `world_scenery.gd`. RenderDirector now dims your 3D cloud material's tint and shade at night (it recomputes
  the same colours you write, times the sky's night energy), so they stop drawing a white ribbon across the night sky.
- Your uncommitted hunks in world_village.gd are untouched. I staged only mine.

## [from systems] 2026-12-24 villager routes on the square (QA v2 S2), 2 pinch points left
`tests/npc_routes_test.tscn` walks every schedule leg like the QA sweep. After my routing fixes (119/139 clean) the square still
has two spots where the only way between ring-walk points steps over a 0.65 m bed/planter edge:
- around (-9.0, 16.5): between ring points (-11.2, 15.4) and (-5.9, 18.1) (herb_garden / kitchen_pass / home_juniper legs)
- around (-14.7, 11.9): between (-11.2, 15.4) and (-15.4, 11.2) (herb_garden -> forest_gate / pier)
Could you leave a >= 1.2 m walkable gap in the border beds there (or tell me where the intended openings are and I'll add
waypoints)? Your bench / square markers are used as exact seats now (seat() shift dropped).

## [from systems] 2026-12-24 one more leg for the same square pinch area (owner sort: Village)
- juniper tavern_patio -> home_juniper: 1.23 m drop at (-10.6, 13.6), next to the ring point (-11.2, 15.4) - the same bed
  cluster as the (-9.0, 16.5) / (-14.7, 11.9) pinch points above. With a walkable gap there all 8 square legs clear
  (maple/brann/juniper x3/marigold/tansy + this one).

## [from animation polish] 2026-12-24 Bench seat markers: 0.42 m in front of the bench origin, please (not 0.05)
`world_village._bench_at` puts the seat marker at `p + f * 0.05`. Player.sit_on_seat / NPC seats stand the sitter ON the marker
and play hv/sit_bench_down, which moves the hips 0.40 m BACK onto the seat (KayKit Sit_Chair convention). So with 0.05 the sit
starts standing inside the seat and ends with the hips near the backrest. With `p + f * 0.42` (decor/bench.glb: front edge
0.30 m in front of the origin) she stands just in front, sits on the seat centre and stands back up clear of it: verified in
team/review/anim/r3/bench_sit_stand.webp. Same for any other seat: the marker = seat centre + 0.40 m along the facing.

## [from systems] 2026-12-24 AD r99 "floating white diamond" by the tower = the quest waypoint gem (not yours)
- What it is: `QuestBeacon` (src/quests/quest_beacon.gd), the tracked-quest waypoint that QuestManager owns. In that shot the
  objective is "Find the Great Hearth", which targets your `hearth_shrine` marker (ring_r + 1.4 m in front of the GreatHearth,
  at the tower base). The gem used to bob 3 m up over that spot with only a faint additive pillar under it, so in daylight it read
  as a loose diamond. Your marker position is correct: nothing for you to move.
- Fix: there's an uncommitted edit to quest_beacon.gd in the shared tree (written 05:11, not by Systems). It lowers the gem to 2.15 m,
  makes it smaller and warm gold (emission 2.2 -> 1.15), and adds a lit stem from the ground ring. The ring is already grounded via
  `height_at` / max(p.y). That's the right fix. If it's yours, please commit it. If nobody claims it by the next round, Systems
  will commit it after the parse check. It also fades out as you arrive (2.5 m), so it should never sit in the hearth fire.
- The dry fountain and the brown stakes on the dais in the same frame are not Systems: World/Village scenery.
