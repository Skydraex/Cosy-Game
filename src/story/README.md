# Narrative (src/story/) — Hearthvale's lore, villagers, schedules, dialogue and quests

Pure data (JSON in `data/`) plus small static GDScript loaders. No gameplay code.
Validate after every edit: `python3 src/story/tools/validate.py` (JSON parses, every villager/marker/item/event/quest reference
resolves or is on the requested lists). Godot parse check: `godot --headless --check-only --script res://src/story/story.gd` (also story_db.gd, quest_data.gd). `tools/story_check.gd` exercises the loaders but `--script` runs currently stall at boot in the shared environment (before any script code runs).

## Files
| file | what |
|---|---|
| `story.gd` | `class_name Story` — static, cached access to everything (see header for the API) |
| `story_db.gd` | `class_name StoryDB` — the same data in the **NPC team's** format (`villagers()`, `conversations()`, `dialogues()`, `smalltalk()`, `schedule_for()`) |
| `quest_data.gd` | the **Quests team's** format (`chapters()`, `quests()`, `npc_names()`), loaded by path from `src/quests/quest_db.gd` |
| `data/lore.json` | the valley, the Hearthlight, history, why the player arrives (Orrin's letter), calendar, places, waystones, secrets (+ discovery text), glossary |
| `data/villagers.json` | 10 villagers + friendship rules: bio, personality, look (CharacterModel appearance + art brief), home/workplace, rest day, gifts, 5 friendship levels with unlock lines, arc + side quests, weather behaviour |
| `data/schedules.json` | per villager `workday` / `restday` / `rain` (/ `storm`) lists of `{at, place, do, activity, bubble?}` |
| `data/dialogue/<id>.json` | greetings by time band, weather lines, friendship talk (levels 1–5), idle, gift reactions, farewell, event reactions, forecast (barnaby/juniper) |
| `data/conversations.json` | 67 NPC-to-NPC chats (2–6 lines; place/hours/weather/days/event/min_chapter tags) |
| `data/smalltalk.json` | generic a/b chats for any pair |
| `data/dialogues.json` | branching first-meeting dialogues `meet_<id>` (NPC node format) |
| `data/quests.json` | main quest "Rekindling the Hearthlight" (5 chapters, 30 steps) + 40 side quests |
| `data/events_flavour.json` | announce/description/end/tips for each Events-team event id (+ `proposed` ideas) |
| `data/notices.json` | notice-board posts (pinned, chapter/weather gated) |
| `data/letters.json` | mail with triggers (new_game, day, quest_complete, friendship, weather) |
| `data/bundles.json` | Hearthlight Ledger: 5 bundle groups (one per chapter), 29 bundles, per character (SPEC v9/v9.1) |
| `data/community_goals.json` | 14 rotating shared Community Board goals for the Social team (SPEC v10) |
| `data/story_items.json` | items the story needs beyond SPEC (quest items, new recipes/placeables) and who owns them |

## Villagers
| id | name | role | home | workplace | rest day |
|---|---|---|---|---|---|
| maple | Maple Honeycrust | baker | home_maple | bakery_counter | Restday (6) |
| brann | Brann Ironbell | blacksmith | home_brann | smithy_anvil | Bloomday (5) |
| posy | Posy Thimblewick | tailor (wardrobe) | home_posy | wardrobe | Mistday (2) |
| fennick | Fennick Pennywhistle | shopkeeper (market stall) | home_fennick | market_stall | Dawnday (0) |
| barnaby | Barnaby Reedsong | retired fisher | home_barnaby | pier_end | Restday (6) |
| juniper | Juniper Fernsby | herbalist / florist | home_juniper | herb_garden | Rootsday (1) |
| rowan | Rowan Birchwell | carpenter (blueprints) | home_rowan | carpenter_yard | Hearthday (3) |
| orrin | Orrin Quillfeather | librarian & stargazer, quest guide | home_orrin | library_door | Hearthday (3) |
| pip | Pip Clover (+ dog Biscuit) | kid explorer, Maple's niece | home_maple | playground | Restday (6) |
| marigold | Marigold "Goldie" Ambershaw | tavern keeper | home_marigold | tavern_bar | Rootsday (1) |

Week: Dawnday, Rootsday, Mistday, Hearthday (market day), Starday (music night), Bloomday, Restday. `weekday = (day-1) % 7`.

## Key rules
- **Friendship**: levels 1–5 at 0/100/250/450/700 points. Talk +10/day, gift love +80 / like +40 / neutral +15 / dislike −20, one gift per
  villager per day, quest reward friendship = points. Each level has an `unlock_line` and usually unlocks a side quest.
- **Schedules**: pick `storm` (if present) > `rain` (rain/storm) > `restday` (weekday == rest_day) > `workday`. Each entry runs until the next.
- **Weather ids**: clear, cloudy, rain, storm, fog, windy, rainbow. `Story.normalize_weather` maps the Weather team's `partly_cloudy`/`overcast` → `cloudy`.
- **Event ids** = Events team's (`starfall, grand_oak, golden_shoal, wisp_chase, merchant, rainbow_bloom, lantern_night, giant_crop,
  ore_surge, mushroom_ring, lost_pet`); aliases (`lost_pet` → `lost_pet`) in `Story.EVENT_ALIASES`.
- **Quest objective types**: talk_to, gather, deliver (`npc` always set), visit, catch_fish (`any`/`pool`/fish id), catch_bug, craft,
  build (buildable id / `room`), plant/harvest (crop id), reach_skill_level, attend_event, find_secret. Lines prefixed `Name: ` are
  spoken by that villager; `{player}` = player name.
- No real people's names or personal details anywhere; all names are invented.

## Bundles (per character, single-player first)
Groups: g1 Hearthside Room (ch1, restores the plaza Wishing Fountain), g2 Timberwright's Room (ch2, Murmur bridge), g3 Lakeside Room
(ch3, boathouse), g4 Starwatch Room (ch4, observatory lit), g5 Hearthkeepers' Room (ch5/post-game, the Great Hearth's Starlit Crown).
Slot = any one of `accept` × `qty`; bundle needs `required` slots (default all). Event-only items only in optional/"any of" slots
(validator enforces solo completability). Quest objective `complete_bundle`: `<bundle id>` | `any:<group>` + count | `group:<group>`.
Badge: `Story.bundle_wanted_items(unlocked_groups, filled)`.

## Main quest — "Rekindling the Hearthlight"
1. **A Spark in the Hearth** — arrive via Orrin's letter, get a Hearthspark, claim a plot, soil, carrots, share a harvest, cook a welcome supper; the ember glows; open the Hearthlight Ledger.
2. **Roots and Branches** — Brann: copper ore, smelting, copper axe, oak; Rowan: first room blueprint, furniture, housewarming.
3. **What the Water Remembers** — Barnaby: fishing, bait tiers, rare bubbling pools, the cave behind the waterfall (secret), supper on the pier.
4. **Lanterns in the Dark** — the Starfall Ruin (secret), dragonflies + Hearth Lanterns, light the four waystones, Pip's Rootway tunnel to the Hidden Glade (secrets), attend an event.
5. **The Great Rekindling** — festival council, Juniper's Sunken Garden (secret), Brann's new Hearth grate, the feast, Lantern Night, return the Hearthspark: the Great Hearth blazes.

## Known gaps / dependencies
- Markers: all 55 names are requested from World (`team/inbox/world.md`); `team/MARKERS.md` was still empty at hand-off.
- Story items/recipes/placeables await Gameplay/Farm/Art (see `data/story_items.json` `status`). `Story.ensure_items_registered()` is a
  runtime fallback for quest-only items.
- `music_night`, `firefly_bloom`, etc. are only `proposed` events; no quest depends on them.
