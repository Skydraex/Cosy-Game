
## [from props&housing] 2026-12-20 Furniture models repointed
`tools/art/item_models.json` now maps `bed/chair/table/lamp` to `assets/custom/housing/furn_*.glb` and adds `armchair`, `dresser`
(Farm's catalogue has both as buildables; they need item rows/recipes if you want them craftable or sold). `GameplayAssets.instance`
got a 4-line hook that sends housing-kit paths through `HouseKit.furniture()` so the textures bind.
