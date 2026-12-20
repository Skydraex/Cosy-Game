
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
