# NPC team — villager runtime (`src/npc/`)

Entry point: `npc_manager.gd` (`class_name NpcManager`) → node **`/root/Main/WorldRoot/NPCs`** (group `npcs`).

| file | what |
|---|---|
| `npc_manager.gd` | Loads data, spawns villagers, schedules (host), NPC-to-NPC conversations, barks, weather/event reactions, talking/gifts/friendship, replication |
| `npc_villager.gd` | `NpcVillager`: CharacterModel body, path following, activities, speech bubble, name tag, quest marker, umbrella, interactable |
| `npc_places.gd` | `NpcPlaces`: marker → position/facing/seat/door; routes via the World navmesh or a fallback waypoint graph (AStar3D over plaza rings, roads, markers) |
| `npc_data.gd` | `NpcData`: loads Narrative's `StoryDB` (or `src/story/*.json`, or the built-in samples) and normalises it |
| `npc_sample_data.gd` | 3 sample villagers, only used when Narrative's data is missing |
| `npc_dialogue_box.gd` | `NpcDialogueBox`: bottom-centre dialogue box (own CanvasLayer 12): live 3D portrait in a SubViewport, name/title, hearts, typewriter + voice blips, choices |
| `npc_hearts.gd` | Five friendship hearts (partial fill, pulse on gain) |
| `npc_bubble.gd` | `NpcBubble`: billboarded speech bubble (rounded cream panel + tail shader, elastic pop, distance fade) |
| `npc_pet.gd` | Procedural pup that follows its owner (Pip's Biscuit), sits, wags, barks bubbles |

## Public API (NPCs node)
- `get_npc(id) -> Node3D`, `npc_ids() -> Array`, `npc_data(id) -> Dictionary`, `get_npc_position(id) -> Vector3`
- `say(id, text, secs := -1)` — bark bubble (host: everyone sees it; client: local only)
- `start_dialogue(id, dialogue_id)` — run a node-graph dialogue (`{start, nodes:{id:{who,text,next | choices:[{text,next,friendship,flag,…}]}}}`)
- `register_dialogue(id, dict)` — add a dialogue at runtime (Quests)
- `set_quest_marker(id, kind)` — kind `"" | "available" (gold !) | "turn_in" (gold ?) | "progress" (grey ?) | "main" (violet !)`; local per player
- `friendship(id) -> int`, `friendship_level(id) -> 1..5`, `friendship_level_name(id)`, `add_friendship(id, pts)`
  (thresholds 0/100/250/450/700; talk +10 once a day; gifts love +80 / like +40 / neutral +15 / dislike −20, one per day;
  Narrative's `StoryDB.gift_reaction` overrides tier/line/points). Stored in `GameState.profile["npc"][id] = {points, met, talk_day, gift_day}`
  → saved with the character.
- `gather(place_or_pos, ids := [] (all), hours := 2.0, activity := "cheer")`, `release(ids := [])` — Events (host only)
- `resync()` — re-place everyone at their scheduled spot (time skips do this automatically)
- `weather_state()`, `raining()`, `is_dialogue_open()`
- static `NpcManager.talk_hook: Callable(npc_id) -> String` — return a dialogue id to open instead of small talk (Quests)
- Signals: `talked_to(id)`, `gift_given(id, item_id, reaction)`, `friendship_changed(id, points, level)`,
  `dialogue_choice(id, dialogue_id, node_id, index, choice)`, `dialogue_closed(id)`, `conversation_started(convo_id, ids)`
- Villager nodes: group `npc` + `interactable`, properties `id`/`npc_id`, `data`, `head_point()`.

## How it works
- **Schedules** (host): every 0.5 s each villager's entry for `GameState.hour_float()` is resolved —
  `StoryDB.schedule_for(id, day, weather)` (workday / rest day / rain / storm) — to a concrete spot. Several villagers at one
  place are spread out: chatters stand in a ring facing each other, sitters share benches, workers stand side by side.
  Indoor places (`*_inside`, `inside_<id>`, sleep) walk to the door and "go in" (shrink-poof, hidden + collision off).
  Entry `bubble` text is said on arrival. Time jumps (>30 min) re-place everyone.
- **Movement**: navmesh route (`NavigationServer3D.map_get_path`) when World's region is baked, else the waypoint graph.
  Pure-pursuit steering (1.5 m look-ahead), eased yaw, moves along its facing (turns are arcs), slows into turns and stops;
  gait blend + playback speed matched to ground speed (no foot sliding, children cycle faster); runs when >55 m late.
  Raised walkways (pier) keep the deck height.
- **Activities**: work (verb → clip: forge→`hv/hammer_tap`+hammer, bake→`hv/cook_stir`, sell/sew/saw→`hv/craft_bench`,
  read/watch→`hv/emote_think`, garden→`hv/harvest_pull`, water→`hv/water_pour`, play→`hv/emote_dance`…) with breathers;
  sit/eat on benches (`hv/sit_bench_*`, `hv/eat`); fishing loop (`hv/fish_cast → fish_wait → fish_catch → fish_show`);
  idle glances; stroll loops around a spot; cheer; worried. KayKit clips are the fallback for every hv clip.
  Clip choice is rig-safe: `NpcVillager.model_has(model, clip)` asks the villager's own AnimationTree, where CharacterModel
  registers only the library matching that body's rig (`hv_kaykit` for KayKit bodies, `hv` builds for v2 humanoids), so
  villagers never play a clip whose tracks don't match their skeleton. Looks stay data-driven (appearance dicts), so v2 bodies drop in.
- **Conversations** (host): Narrative's scripted chats when all participants are free and within 5 m (honours places, hours,
  weather, weekday, event, `once`, `weight`; cooldown ~a day), else generic small talk between hanging-out pairs.
  Speaker plays `hv/talk_1..4`, listeners `hv/listen` and turn their heads (`look_at_point`); bubbles + positional voice blips.
  `biscuit` lines show over the dog.
- **Weather**: umbrellas (portrait colour) when raining outdoors, villagers' `weather_lines` on change, cheer at rainbows,
  rain/storm schedules from Narrative.
- **Events**: villagers say `event_lines[event]`; `lost_pet` hides Biscuit and sends Pip home worried until it ends.
- **Talking** (local per player): `[E] Talk to Maple` → villager stops and faces you (host hold, via RPC from clients),
  box opens (HUD hotkeys suppressed via `Events.ui_panel_toggled("dialogue", true)`), Quests' talk_hook → `meet_<id>` on
  first meeting → small talk (greeting / friendship-level lines, "Give <held item>", "Tell me about yourself", "Goodbye!"),
  level-up unlock lines, farewell bubble. E/Space/Enter/click advance or skip typing, 1–9 pick choices, Esc closes.
- **Indoors / asleep (knock)**: a hidden villager keeps a prompt, `[E] Knock for <name>`, at the door they went in by, and
  their quest marker stays visible there. Knocking runs the normal talk flow (quest talk_hook included); the villager steps
  out and is visible while you talk (host: `holders` non-empty in state "hidden" → `net_hidden = false`), then goes back in.
  Housemates share a door: a hidden villager with no quest marker gives up the prompt when a hidden housemate within 3 m has one.
- **Personal space (P13)**: planned standing spots are spread to at least `MIN_SEPARATION` (1.2 m) (`_spread_plan`), and the host
  gently slides any two visible, non-seated villagers apart when they are closer than that (`_separate`, walking pace; someone
  walking past gives way less). Chat partners therefore face each other about 1.2 m apart.
- **Quest villagers win the prompt**: a villager with no quest marker returns no prompt while a villager with an
  available / story / turn-in marker stands within talk range of the player (Pip beside Orrin used to take the [E]).
- **Co-op**: villagers are created identically on every peer; the host simulates and a `MultiplayerSynchronizer` per villager
  (10 Hz, visibility granted on `Net.peer_ready`) replicates `net_pos/yaw/speed` (always) and `net_anim/hidden/held/umbrella/gesture`
  (on change). Clients interpolate. Bubbles/convos go by reliable RPC. Dialogue and friendship are local.
- **Performance**: AnimationTree in manual mode; advanced every frame <40 m, every 2nd <75 m, every 4th beyond; models culled >130 m.

## Tests
- `tools/godot.sh --shot /tmp/n.png 8 --script=res://tests/npc_steps.gd [--npcout=/tmp/npc]` → `_work`, `_plaza`, `_plaza2`,
  `_dialogue`, `_gift`, `_rain` screenshots + `[npc]` state dumps.
- `tools/godot.sh --headless res://tests/npc_knock_test.tscn` — night: every hidden villager can be knocked for through the
  player's real interaction scan, answers the door, mq1_1's talk_to step completes, goes back in; day: normal "Talk to" (15 checks).
- `tests/npc_parse.gd` parse check (headless, no autoloads — only look at "Parse Error" lines).

## Known gaps
- No door-open animation/sound for villagers yet; Housing doors only open for group `player` (villagers never enter player houses).
- Bed clips (`hv/bed_*`) unused — villagers sleep hidden indoors.
- Umbrella hangs from the shoulder rather than tracking the hand.
- Charart per-villager scenes (`look`) are not used yet; villagers use CharacterModel appearance dicts.
