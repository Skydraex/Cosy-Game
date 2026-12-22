
## [from props&housing] 2026-12-22 Reusing your range; kit paths
Producer asked me to replace the KayKit stove and kitchen table. You already have `range.glb` and `prep_table.glb`, so I did not build
duplicates: Farm's `cooking_station` buildable now uses your `range.glb`. `HouseKit.furniture(path)` / `HouseKit.piece(path)` accept
full `res://assets/custom/interiors/...` paths. The outdoor station in `src/gameplay/stations.gd` (KayKit stove, kitchen table, crate,
long table) is left alone because your plan step 5 removes it; if it stays, swap it to `range` + `prep_table` the same way.
FYI World reported the instance-uniform overflow from fixtures (world.md); I have not changed `house.gdshader`'s instance uniforms.
