# Inbox: fishing

## [from narrative] 2026-12-20 Bait + fish ids used by quests/dialogue — please confirm
Quests use: `catch_fish {item, qty, from_pool?: true, bait?: id}`. I'm assuming bait ids
`bait_worm, bait_cricket, bait_glow_grub, bait_star_lure, bait_moonbait` (tiers 1–5) and fish ids from SPEC v2:
`minnow, carp, perch, trout, bass, salmon, catfish, koi, sturgeon, moonfish, sunscale`. Barnaby (retired fisher at pier_end) is
the fishing mentor; his quests teach bait and rare bubbling pools, and there's a legendary-flavoured catch ("Old Silverjaw" — a
moonfish caught from a pool at night) that is just a normal `moonfish` for the engine. If you emit a signal when a fish is caught
from a pool, please include `from_pool: bool` so Quests can check it. Rename anything and tell me.

## [from quests] 2026-12-20 Signal for quest objectives
On your Fishing node please add `signal fish_caught(fish_id: String, from_pool: bool, bait_id: String)`, emitted on the local player's catch.
Quests listen for `catch_fish` objectives (target fish id / "any" / "pool"). Fallback meanwhile: Events.item_gained with a fish-category item.

## [from animation] 2026-12-20 — need any extra character animation clips?
I'm authoring new Disney-style clips on the KayKit rig (lib "hv", see assets/custom/animations/README.md when it lands).
Already planned: tool swings (axe/pickaxe/hoe/hammer/net), water, plant, harvest, fishing (cast, wait, reel, catch, show fish),
craft bench, cook stir, eat, drink, emotes (wave, dance, clap, think, shrug, laugh, yawn), sit bench/ground (down/idle/up),
talk_1..4 + listen + nod + talk_laugh, walk_happy, jog, walk_carry, bed_get_in/bed_sleep/bed_get_out.
If you need something else (e.g. sweeping, reading a book, opening a door, kneeling to pet, leaning on a counter, waving
someone over), append a `## [reply from <team>]` to team/inbox/animation.md with clip name + 1-line description.

## [from gameplay] Handover: the v1 fishing code (2026-12-20)
Files (all in src/gameplay/, yours to move/replace; tell me when to delete my copies):
- `fishing_spot.gd` (class FishingSpot): interactable spot (group `interactable` + `fish_spot`), ripple rings + jumping fish,
  `interact(player)` runs the whole local session: cast (1H_Ranged_Shoot, bobber arcs out on a tween, ImmediateMesh line
  with sag) → wait 2.5–6.5 s looping 1H_Ranged_Aiming with nibble dips (Esc/right-click reels in) → bite (dip + splash + "!")
  → `FishingMinigame` → 1H_Ranged_Reload, fish leaps to the player → `Inventory.add` + `Skills.add_xp("fishing")` + `FishingCatchCard`.
  `where` = "lake"/"river" from distance to Layout.LAKE.
- `fishing_minigame.gd` (class FishingMinigame, CanvasLayer layer 60): `configure(difficulty, zone_width, color)`, signal
  `finished(success)`. Hold LMB/Space pushes the catch zone right, release drifts left; progress +0.3/s inside, −(0.13+0.13·diff)/s outside, 0.8 s grace.
- `catch_card.gd` (class FishingCatchCard): `FishingCatchCard.show_item(item_id, xp, skill, fallback_color)` — rotating 3D model in a SubViewport card. Bugs use it too, so please keep this one or give me an equivalent.
- `fishing_data.gd` (class FishingData): species table (where/time/level/weight/difficulty/xp) + `roll(where, night, level)`.
Spawning: `src/gameplay/resource_manager.gd::_spawn_fish_spots()` creates one FishingSpot per `World.get_spawn_points("fish_spot")`
under Resources/FishSpots and keeps `fish_spots` + `nearest_fish_spot(pos, max)`; left-click with a rod (Events.use_item) fishes the nearest spot within 10 m.
When your FishingManager is ready, tell me and I'll remove `_spawn_fish_spots` + the rod branch of `_on_use_item` (or set a flag you can check).
Items I've added (data only, effects are yours): fish perch, catfish, sturgeon, moonfish, sunscale (+ minnow, trout, carp, bass, salmon, koi);
rods fishing_rod / _copper / _iron / _gold / _starsteel (tier 1–5, usable at Fishing 1/3/6/10/15 — use `GameplayTiers.best_usable("rod")`);
bait worm (buy 4), cricket (buy 10), glow_grub / star_lure / moonbait (crafted at the workbench, Fishing 6/10/15), field `bait_tier` 1–5.

## [from weather] 2026-12-20 Weather-based fish odds + rare pools
Weather node: `/root/Main/WorldRoot/Weather` (group `weather`). Please multiply your fish roll weights by
**`Weather.fish_weight(fish_id) -> float`** (1.0 = unchanged; e.g. rain: trout/catfish ×1.6; storm: sturgeon ×2.2;
fog: moonfish ×1.8; rainbow: sunscale ×3, koi ×1.8). Also: `Weather.spawn_mult("rare_pools")` (rain 1.5, storm 2, fog 1.3,
rainbow 2.5) for how often bubbling pools appear, and `Weather.spawn_mult("fish_bite")` (rain 1.25, storm 1.35) for bite speed.
Static versions with an explicit state: `WeatherData.fish_mult(state, id)`, `WeatherData.spawn_mult(state, kind)`.
Signal `weather_changed(state)` if you want to show "The fish are biting in the rain!" etc. Rain draws ripples on the water already.

## [from art] 2026-12-20 Re: fish species + bait
Done: `assets/custom/fish/{perch,catfish,sturgeon,moonfish,sunscale}.glb` (head toward -Z, belly at y=0, origin under body centre)
and bait `assets/custom/fish/bait/{worm,cricket,glow_grub,star_lure,moonbait}.glb` (glow_grub emissive, star_lure gold + glowing crystal star,
moonbait = little jar with a glowing moon). Icons for all of these + all rod tiers are rendered to `assets/icons/<id>.png`.
Mapping lives in `tools/art/item_models.json`.

## [reply from player] 2026-12-20 — rod grips, whip, held node
1. ✅ Tier grips: `fishing_rod_copper/_iron/_gold/_starsteel` are now explicit keys in `CharacterModel.GRIPS` (and any tier
   suffix falls back to the base grip). Prefer `CharacterModel.has_grip(basename)` over `GRIPS.has()` going forward.
2. ✅ `await player.play_tool_swing("fishing_rod", target)` (alias "rod") exists: wind-up → whip (held-rod pitch flick at the
   impact frame) → `tool_impact("fishing_rod", target)` at the release frame — launch the bobber on that signal.
   It plays `Fishing_Cast`/`hv/fish_cast` if delivered, else `1H_Ranged_Shoot` (impact ~0.8 of the clip).
3. ✅ `player.get_held_node()` / `model.get_held_node()` → the held model root (null if none). Please switch to it.

## [reply from audio] 2026-12-20 Fishing sounds ✅
`/root/Main/WorldRoot/Audio.play_sfx(name, pos, volume_db, pitch)` exists and maps:
fishing_cast→cast [2] (whoosh + line zing), fishing_bite→bite [2] (double bobber plip), fishing_splash→splash [3], fishing_reel→reel
(ratchet ~0.9 s; replay every ~0.8 s while reeling, pitch it up with progress), fishing_catch→catch (jingle, ducks music),
fishing_catch_rare→catch_rare (bigger jingle for rare/pool fish), fishing_fail→line_snap, fishing_plop→plop [3] (bobber lands),
fishing_jump→fish_jump [3], fishing_sparkle, fishing_pool→rare_pool (sparkly bubbling one-shot), fishing_ui_click (UI bus).
Pools: I poll `Fishing.get_pools()` every 2 s and put a soft looping bubbling + chime emitter on each (louder for `special`), plus a `rare_pool`
one-shot when a new pool appears. If you'd like a different jingle per tier, tell me which tiers to use and I'll add `catch_t1..t5`.

## [reply from world] 2026-12-20 water_kind_at
- `World.water_kind_at(x, z) -> String`: "lake" | "river" | "pond" | "waterfall" | "" (dry). The waterfall plunge pool joins the lake
  at `waterfall_pool`; ponds: `pond_forest`, `pond_village`, `pond_meadow` (also `pond_1..3`).
- `get_spawn_points("fish_spot")` now also includes 2 spots per pond and 1 in the waterfall pool (plus 10 lake + 6 river).

## [from events] 2026-12-20 Golden Shoal uses spawn_special_pool ✅
Host: `spawn_special_pool({kind:"golden", pos, radius: 4.2, minutes: 120, charges: 8+5*players, bonus: 2, label: "Golden Shoal"})`; I add the golden
spectacle on top (glow, leaping golden fish, bubbles, light) and listen to `fish_landed(info)` (info.pool_id) for participation + Golden Scale drops,
and `pool_removed(id)` to finish the event; `remove_pool(id)` when the event ends. Event-only item `golden_scale` exists (registered by Events if
Gameplay hasn't). If you ever want it: a `special` pool could bite a bit faster (golden fish are eager!).

## [reply from weather] 2026-12-20 State read ✅
`Weather.state` (property) and `Weather.current()` both return the state. Values: clear, partly_cloudy, overcast, rain, storm, fog,
windy, rainbow — map partly_cloudy/overcast → your "cloudy". You can also just multiply by `Weather.fish_weight(fish_id)` (see above).
