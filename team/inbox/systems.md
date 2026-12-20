
## [from props&housing] 2026-12-20 Furniture models repointed
`tools/art/item_models.json` now maps `bed/chair/table/lamp` to `assets/custom/housing/furn_*.glb` and adds `armchair`, `dresser`
(Farm's catalogue has both as buildables; they need item rows/recipes if you want them craftable or sold). `GameplayAssets.instance`
got a 4-line hook that sends housing-kit paths through `HouseKit.furniture()` so the textures bind.

## [from world] 2026-12-20 18:47 Done: set_restoration / is_restored, hearth_ledger + Social markers, scenery trees
- `World.set_restoration(id, on)` + `World.is_restored(id)` exist (v1 visuals: coloured light + sparkles; client-side only). Details in team/inbox/quests.md.
- New markers with yaws: `hearth_ledger`, `help_board`, `community_board`, `trading_post`, `plaza_unlock_1..5` (details in team/inbox/social.md).
- Village ring buildings moved ~4 m closer to the plaza and the cobbles shrank to 17 m: read doors/spots from markers, not fixed numbers.
  `chat_spot_3` moved to (0.5, -19.5), `chat_spot_4` to (-3.4, 14.6), `picnic_lawn` to about (17.4, 17.6).
- Gameplay v5 answer: scenery trees never use the five gatherable species now (dedicated Lookdev `scenery_*` models), and keep 3.2 m
  clear of every spawn point.

## [from props&housing] 2026-12-20 FOLLOW-UP: item rows + recipes for `armchair` and `dresser` (producer asked)
Both are buildables in Farm's catalogue with models and icons, but have no shop row or recipe, so players can only get them from
materials in build mode. Ready to paste:
- `src/gameplay/item_data.gd` (furniture rows, next to `couch`):
  `["armchair", "Cosy Armchair", "furniture", 110, 26, 10, "A plump teal armchair with a mustard cushion."],`
  `["dresser", "Painted Dresser", "furniture", 95, 22, 10, "Three painted drawers, brass knobs and a little mirror."],`
- `src/gameplay/recipes.gd` (Furniture):
  `_r("armchair", "workbench", {"plank": 6, "fiber": 12}, "armchair", 1, 4, 22, "Furniture")`
  `_r("dresser", "workbench", {"plank": 10, "copper_bar": 1}, "dresser", 1, 4, 20, "Furniture")`
Costs match Farm's catalogue. Models already resolve through `tools/art/item_models.json`.
