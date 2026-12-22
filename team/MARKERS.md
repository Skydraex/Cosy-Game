# Named places (maintained by World team)
API: `World.get_marker(name) -> Vector3` (ground-level, NPC-standable), `World.markers() -> Dictionary`,
`World.get_marker_yaw(name) -> float` (facing for seats/tables; 0 = looking along -Z). Unknown names warn and return ZERO.
Coordinates are computed at load from the terrain (deterministic); run
`tools/godot.sh --shot /tmp/x.png 1 --script=res://tests/world_steps.gd --views=village --dump-markers` → `/tmp/world_markers.txt`.

## Village hub (plaza centre = origin)
- `plaza_centre`, `hearth_shrine` / `great_hearth` (the Great Hearth, beside the fountain at (-10.2, 9.0)), `lantern_gathering` (south of the fountain),
  `well` (well at (-7, 17)), `spawn`, `notice_board`, `market_stall` / `shop`, `wardrobe`, `workbench`, `cooking_station`
- `plaza_bench_1..4` (benches around the hearth, yaw = facing the hearth), `chat_spot_1..4` (open spots for 2–3 villagers)
- `fountain` (plaza fountain, SW), `tree_bench` (ring bench under the plaza blossom tree, NE), `hearth_ledger` (lectern spot beside the hearth)
- Social: `help_board` (9, 15.4), `community_board` (-11, 14), `trading_post` (east lawn, clear 7 m), `plaza_unlock_1..5` (verge spots);
  yaw of each = model rotation with its front (-Z) facing the plaza centre
- `home_gate` (v12 Home Gate arch on the west road; yaw = direction of travel), `home_gate_arrive` (return point, facing the village)
- `caravan_spot` (flat spot at the plaza edge, NE), `picnic_lawn`, `playground` (swing under a blossom tree behind the homes)
- Buildings, each with `<role>_door` (outside the door) and `<role>_inside` (point inside — hide NPCs there):
  `home_1` tailor (Posy) · `home_2` florist (Juniper) · `home_3` carpenter (Rowan) · `bakery` (Maple + Pip) · `tavern` (Marigold)
  · `smithy` blacksmith (Brann) · `home_5` cottage_rose (free) · `market` general store (Fennick) · `home_6` cottage_thatch (free)
  · `library` (Orrin) · `windmill_door` · `lake_cottage` fishing hut (Barnaby) · `forest_cabin` (free)
- Work/life spots: `bakery_counter`, `smithy_anvil`, `smithy_forge`, `herb_garden`, `carpenter_yard`, `observatory_deck`/`observatory`
  (high on the library tower), `tavern_bar`, `tavern_hearth`, `tavern_back_door`, `tavern_patio`, `tavern_table_1..3` (= `tavern_patio_1..3`)
- Per villager (maple, pip, brann, marigold, fennick, barnaby, posy, juniper, rowan, orrin): `home_<id>` (door), `inside_<id>`,
  `bed_<id>` (same point inside), `work_<id>`
- `village_gate` (lantern row across the south road where newcomers arrive), `plots_path` (west road towards the plots), `windmill_field`

## Home plots (design v12)
- The four shared-map plots are retired (no `plot_<i>_*` markers). `home_gate` / `home_gate_arrive` lead to the instanced plot (src/home).
- Indoor markers of the walk-in buildings (tavern_seat_*, kitchen_*, smithy_counter, store_counter, tailor_mirror, boutique_door...): team/INTERIORS_V13_PLAN.md section 1.
- `pond_garden` (= `pond_4`): garden pond on former plot land south of the village.

## Waters
- `pier_start`, `pier_end`, `pier_bench`, `lake_shore_west`, `lake_shore_east`, `lake_shore_south`, `golden_shoal` (open lake water,
  y = water level), `river_bridge`, `waterfall`, `waterfall_pool`, `pond_forest`, `pond_village`, `pond_meadow` (= `pond_1..3`)

## Biomes & events
- `forest_gate`, `quarry_entrance`, `quarry_floor`, `meadow_hill`, `starfall_field`, `grand_oak_glade` (clear 12 m), `fairy_glade` (clear 6 m),
  `pet_hide_1..4` (behind the windmill, playground tree, by the well, by the herb garden)
- Waystones: `waystone_forest`, `waystone_quarry`, `waystone_meadow`, `waystone_lake` (`World.set_waystone_lit(name, bool)`)

## Secrets (`World.secret_found(secret_id)` fires within 6 m)
- `secret_hill_tunnel` (= `secret_tunnel_entrance`, forest side), `tunnel_inside`, `secret_hidden_glade` (= `secret_glade`),
  `first_tree_stump` (giant mossy elder stump in the glade)
- `secret_waterfall_cave` (crystal chamber behind the falls), `cave_inside`
- `secret_sunken_garden`, `sunken_garden_stairs` (hidden stair top, behind a hedge)
- `secret_hollow_oak`, `hollow_oak_entrance`, `secret_starfall_ruin` (on meadow_hill)
