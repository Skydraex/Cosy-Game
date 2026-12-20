# Quests (src/quests) — Hearthvale

Quest engine, objectives, journal, HUD tracker, completion fanfare and the world waypoint.
Entry point: `quest_manager.gd` → node **`Quests`** under WorldRoot (class `QuestManager`, group `quests`).

## Files
| file | what |
|---|---|
| `quest_manager.gd` | engine: state, availability, objectives, rewards, NPC conversation hook, team signal hooks + polling fallbacks, co-op summary, UI wiring |
| `quest_db.gd` (`QuestDB`) | loads + normalises data: `res://src/story/quest_data.gd` (Narrative) → `res://src/story/quests.json` → `sample_quests.gd` |
| `sample_quests.gd` | small 2-chapter sample set (npc ids `mayor`, `fisher`, `baker`) used by tests / when Narrative's data is missing |
| `quest_beacon.gd` (`QuestBeacon`) | world waypoint: soft additive light pillar, bobbing star-gem, pulsing ground ring, warm omni light; fades as you arrive |
| `ui/quest_journal_panel.gd` (`QuestJournalPanel`) | Journal (J), extends `UiPanel`: Main / Side / Completed tabs, painted chapter headers, objective checklist, rewards, Track / Abandon, friends' chapter progress |
| `ui/quest_tracker.gd` (`QuestTracker`) | HUD tracker in the `right_quest` slot: chapter tag, title, objective checks + counts, waypoint distance, J hint |
| `ui/quest_fanfare.gd` (`QuestFanfare`) | "Quest complete!" (rewards + confetti), "New quest" card, "Chapter N" title card; queue one after another |
| `ui/quest_chapter_art.gd` (`QuestChapterArt`) | storybook chapter header painted in code (sky, sun/moon, clouds, hills, cottages, trees, waterfall/lantern motifs). Uses `chapters[].art` texture if Narrative provides one |
| `bundle_manager.gd` (`QuestBundles`) | Hearthlight Bundles engine (node `Quests/Bundles`): per-character state, unlocks, donations, rewards, restorations |
| `ledger_spot.gd` (`QuestLedgerSpot`) | the Ledger lectern interactable at marker `hearth_ledger` (glowing pages; golden motes when you carry a needed item) |
| `ui/quest_ledger_panel.gd` (`QuestLedgerPanel`) | Ledger panel ("ledger"): pages (groups), restoration teaser, bundle cards with clickable baskets, "Donate what I have" |
| `sample_bundles.json` | fallback bundle data (Narrative's groups 1–2 keyed to the sample quests) |
| `ui/quest_reward_chips.gd`, `ui/quest_check.gd`, `ui/quest_journal_input.gd` | reward chips, round objective checkbox, J-key handler |

## Data schema (Narrative writes it; see team/inbox/narrative.md)
`chapters() -> [{chapter, title, blurb, art?}]`, `quests() -> [quest]`, optional `npc_names() -> {id: name}`.
```
{id, kind: "main"|"side", chapter (main), title, summary, giver ("" = auto-start), turn_in ("" = completes itself),
 requires: [ids], min_day?, min_level?: {skill: lvl}, min_friendship?: {npc: level 1..5},
 objectives: [{type, target, count=1, text, marker?, npc? (deliver), radius? (visit, default 6)}],
 rewards: {coins, items: {id: qty}, xp: {skill: n}, recipes: [ids], blueprints: [ids], friendship: {npc: points}},
 dialogue: {offer: [lines], progress: [lines], complete: [lines]}}   # lines may contain {player}
```
Objective types: `talk_to` npc · `gather` item / `cat:<category>` (gains after accepting) · `deliver` item + `npc` ·
`visit` marker · `catch_fish` fish / `any` / `pool` · `catch_bug` bug / `any` · `craft` item / `any` ·
`build` buildable / `room` / `any` · `plant` crop or seed / `any` · `harvest` crop / `any` · `reach_skill_level` skill (count = level) ·
`attend_event` event / `any` · `find_secret` secret marker · `complete_bundle` (see Bundles).

Rules:
- Main chapters unlock in order (all main quests of earlier chapters done). Inside a chapter, `requires` chains quests.
- `talk_to` / `deliver` objectives open only after every earlier objective is done (so "report back" lines come last).
- `find_secret` remembers discovered secrets in `profile.quests.secrets`; later quests about the same secret tick immediately.
- Accepting a quest from a villager auto-ticks leading "talk to <that villager>" objectives.
- A quest with `turn_in` waits for you to talk to that villager; otherwise it completes the moment the last objective ticks.

## Progress + save
Per player in `GameState.profile["quests"] = {active: {id: {p: [ints], day, ready?}}, done: {id: day}, tracked: id, v: 1}`,
saved with the character (`GameState.save_character()` is also called on each completion).
Quest unlocks: `GameState.profile["unlocks"] = {recipes: [ids], blueprints: [ids]}` (Gameplay/Housing read these); blueprint
items are also added to the bag when ItemDB has them.

## Public API (node `/root/Main/WorldRoot/Quests`)
- Signals: `quest_accepted(id)`, `quest_progressed(id)`, `quest_ready(id)`, `quest_completed(id)`, `chapter_started(n)`,
  `tracked_changed(id)`, `coop_changed`, `changed`.
- `report(type, target := "any", qty := 1, extra := {})` — **any system can report an action** (`extra.from_pool`, `extra.room`).
- `npc_interact(npc_id, auto_accept := true) -> {lines, quest_id, action: offer|progress|deliver|turn_in, speaker}` — talk/deliver/turn-in.
- `get_dialogue(npc_id)` (peek), `dialogue_finished(npc_id, quest_id, action)`, `npc_marker_state(npc_id)`.
- `accept(id)`, `complete(id)`, `abandon(id)` (side only), `set_tracked(id)`, `tracked_id()`, `is_active/is_done/is_available(id)`,
  `progress_of(id)`, `current_chapter()`, `chapter_progress(n) -> Vector2i(done, total)`, `chapter_unlocked(n)`.
- `open_journal({tab: main|side|done, quest: id})`, `close_journal()`, `toggle_journal()`; `Events.open_panel("journal", {})` works too.
- `waypoint_position()`, `marker_position(name)`, `npc_position(id)`, `reload_data(force_script_path)` (tests).

## Hooks into other teams (connected when present, re-checked every 3 s)
| source | used for | fallback when absent |
|---|---|---|
| `NPCs`: `NpcManager.talk_hook` (static) → we return a generated dialogue id (`quest__<npc>`) built from quest lines; offers end with "I'll help!" / "Maybe later." choices (`dialogue_choice` → accept). `set_quest_marker(id, ""/available/main/progress/turn_in)`, `get_npc`, `npc_data`, `friendship_level`, `add_friendship` | talk_to, deliver, offers, turn-ins, markers | `talked_to(npc_id)` → `npc_interact` + toast |
| `Fishing.fish_landed(info)` (`in_pool`) / `fish_caught(id, size)` | catch_fish | fish-category `item_gained` |
| `Resources.bug_caught(id)`, `Resources.crafted(recipe, item, qty)` (both live) | catch_bug, craft | bug `item_gained`; craft = recipe output gained + its skill XP in the same frame |
| `Farm.crop_planted / crop_harvested / building_placed` | plant, harvest, build | seed removed + farming XP same frame; crop gained + farming XP; polling `GameState.world.plots[*].buildings` owned by me |
| `Housing.room_built(blueprint_id, owner)` | build `room` | — (live) |
| `Events.event_attended(id)` | attend_event | — |
| `World.secret_found(id)` (live), `World.markers()` (cached 5 s) | find_secret, visit, waypoints | polling distance to markers; Layout-based fallback positions |
| `HUD.register_panel / add_widget("right_quest") / minimap.set_waypoint` | journal, tracker, minimap pin | own CanvasLayer journal + tracker following the minimap |
| `Audio.play_ui("quest_accept"/"notify"/"page_turn")`, `Audio.stinger("quest_complete")` | sounds | gameplay `Sfx` |
| `World.set_hearth_level(0..1)`, `World.set_waystone_lit(name, true)` (host) | Great Hearth brightens after mq1_5/2_5/3_5/4_6/5_6 (0.2→1.0); waystones light in mq4_3/mq4_4 | — |
Events bus: `item_gained`, `xp_gained`, `level_up`, `inventory_changed`, `new_day`, `player_spawned/despawned`, `ui_panel_toggled`, `build_mode_changed`.

## Always a next step (playtest P10)
The owner finished "place the farm" and saw nothing: the next quest (Maple's) has a giver, so nothing was active and the tracker hid.
- `Quests.next_step() -> {}` or `{kind: "offer"|"wait", quest, npc, title, text, sub}` whenever no MAIN quest is active:
  "offer" = talk to `npc` to start the next story quest; "wait" = it is blocked and `text` says by what (level, day, friendship).
- The HUD tracker shows a **NEXT STEP** card ("Talk to Maple Honeycrust / New story quest: First Seeds") with distance, the world
  beacon + minimap pin point at that villager, a toast repeats it 3 s after a quest completes, and a tracked side quest gets an
  extra "Story: Talk to X" row. The tracker is only hidden when the whole story is finished.
- Chapter 1 is doable with what the quests hand out: mq1_2 places the 4 soil plots Orrin gives, mq1_3 plants 4 carrots (was 6,
  which needed 2 more plots from the shop that nothing mentioned).
## Home Gate (DESIGN v12)
Objective type **`go_home`** ("Go through the Home Gate to your home plot"): ticks on `Home.travel_finished(pid)` for your own plot,
on `Events.plot_claimed(pid, you)`, or when you stand on your own plot; already done if the character has a plot. Marker `my_plot`
= the `home_gate` marker while you are in the valley, the plot centre inside it. While you are inside a plot every valley target
is routed to the return gate (`Home.return_gate_position(pid)` if it exists, else plot centre + 16 m south).

## Hearthlight Bundles (SPEC v9 + v9.1 — per character)
Data: Narrative's `res://src/story/data/bundles.json` (`ledger`, `groups[{id, order, chapter, unlock.after_quest, restores, reward,
bundles[{id, name, villager, required?, slots[{accept:[ids], qty}], reward}]}]`).
- A group (Ledger page) unlocks for a character when that character finishes `unlock.after_quest` (g1 after mq1_1, then one per chapter).
- A slot takes ANY ONE of `accept` × `qty`; partial donations allowed; it locks to the first item donated. A bundle completes when
  `required` slots are filled (default all). All bundles of a group → group reward + restoration fanfare + `World.set_restoration(id, true)`.
- State: `GameState.profile["bundles"] = {slots: {bid: [qty]}, items: {bid: [item]}, done: {bid: day}, groups_done, unlocked, tokens, titles}`.
  Nothing goes in `GameState.world`; nothing is networked — a friend's donations never touch your Ledger.
- API (`Quests/Bundles`): `is_item_needed(item_id)` (badge + sell confirm; cached), `slots_needing(item_id)`, `donate(bundle, slot, item, qty=-1)
  -> int` (bag first, tops up from personal storage via Farm.storage_take), `donate_all(bundle)`, `get_bundles()` (UI snapshot),
  `best_item_for`, `owned`, `objective_value(target)`, signals `bundles_changed`, `slot_filled`, `bundle_completed`, `group_completed`,
  `group_unlocked`. Static `QuestBundles.needed(item_id)`.
- Hearth Token rewards are paid into Social's wallet (`Social.credit_tokens`), so they can be spent at the Token Stall.
  `bundles.tokens` = lifetime earned from bundles, `bundles.owed` = waiting for a Social node (paid on the next unlock check).
- Reward items never get lost on a full bag: `Quests.give_item(id, qty)` (quests and bundles) keeps the rest in
  `profile.quests.owed {id: qty}` and hands it over on the next inventory change with room (`owed_items()` for UI).
- Quest objective `complete_bundle`: target `any:<group>` (bundles done in group), `group:<group>`, `<bundle_id>` or `any`; bundles filled
  before the quest was accepted count straight away.

## Co-op
Each client owns its own quest progress. Peers exchange only a chapter summary
(`{name, chapter, chapter_title, done, total, quest_title, finished}`) via `_rx_coop` RPC when a player spawns and after
every change; the journal's Main tab lists "Friends' journeys". Nothing else is shared.

## Tests
- `tools/godot.sh --headless res://tests/quests_flow_test.tscn` — plays Narrative's real Chapter 1 by simulating every
  objective (teleporting to markers, emitting team signals), then runs engine checks on the sample data (accept, progress,
  locked hand-ins, pool fish, rewards/unlocks, chapter unlock, tracking, save/load round-trip, co-op summary, journal open/close).
- `tools/godot.sh --headless res://tests/quests_bundles_test.tscn` — bundles: story unlock, partial/"any of" donations, badge flipping
  off, any-N-of-M bundles, rewards, group completion, complete_bundle objectives, two characters with different progress, save/load, panel.
  Also: full-bag rewards owed then paid, and a fourth character playing ALL five pages of the live data (unlock chain
  mq1_1..mq5_1, all 29 bundles completable, every reward item registered, tokens reach the Social wallet, get_bundles() shape). 73 checks.
- `tools/godot.sh --headless res://tests/quests_newplayer_test.tscn` — a fresh character plays ALL of Chapter 1 through real
  interactions: villagers via the player's [E] + the dialogue box (accept choices), Home Gate travel, soil through Farm's
  placement request, hoe / seeds / watering can / harvest by real clicks, cooking via Crafting, bundles at the Ledger. After
  every step it asserts the tracker is visible with an objective or a NEXT STEP pointer (55 checks, ~95 s on the remote machine).
  Stand-ins: walking (teleports beside things) and foraging (items added).
- `tools/godot.sh --shot /tmp/q_end.png 6 --script=res://tests/quests_shot_steps.gd --qout=/tmp/q` — screenshots of the
  tracker + beacon, journal (main/side/completed), new-quest card, fanfare and chapter card.

## Known gaps
- No quest-giver choice for multiple simultaneous offers from one villager (offers come one per conversation, in data order).
- Waypoint for `gather`/`catch_*` objectives only shows when the data gives a `marker`.
- Co-op: no shared/party quests by design (owner asked to keep it simple).
