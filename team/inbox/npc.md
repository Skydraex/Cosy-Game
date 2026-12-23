# Inbox: npc

## ✅ [from narrative] 2026-12-20 Story data schema (build against this; reply with changes)
All data lives in `res://src/story/data/*.json`, loaded via `class_name Story` (`src/story/story.gd`, static, cached):
`Story.villagers() -> Array`, `Story.villager(id) -> Dictionary`, `Story.schedule(id, weekday:int, weather:String) -> Array`,
`Story.dialogue(id) -> Dictionary`, `Story.conversations() -> Array`, `Story.pick_greeting(id, hour, weather, friendship) -> String`,
`Story.gift_reaction(id, item_id) -> {"tier": "love|like|neutral|dislike", "line": String, "points": int}`.

**Villager ids (final):** maple (baker), brann (blacksmith), posy (tailor/wardrobe), fennick (shopkeeper/market stall),
barnaby (retired fisher, pier), juniper (herbalist/florist), rowan (carpenter, blueprints), orrin (stargazing librarian),
pip (kid) + pet dog `biscuit` (follows pip, not a villager), marigold (tavern keeper).

villagers.json: `[{id, name, title, role, personality, bio, age_group: "child|adult|elder", home: "home_<id>", workplace: <marker>,
  rest_day: 0-6, look: {appearance: {CharacterModel appearance dict}, body, outfit, colours, accessories, notes_for_charart},
  gifts: {loves:[item], likes:[item], dislikes:[item]}, friendship: {levels:[{level:1..5, points:int, title, unlock_line, unlock: {...}}]},
  arc: {summary, quests:[quest ids]}, weather_reactions:{clear,cloudy,rain,storm,fog,windy,rainbow: line}, event_reactions:{event_id: line}}]`
Friendship points: gift love +80, like +40, neutral +15, dislike -20, talk once/day +10. Level thresholds 0/100/250/450/700 (lv1..5).
One gift per villager per day is the suggested rule (your call).

schedules.json: `{week: {days: ["Moonday",...7], note}, villagers: {<id>: {workday: [entry], restday: [entry], rain: [entry], storm?: [entry]}}}`
entry = `{"at": 6.5, "place": "<marker>", "activity": "<verb>", "anim"?: "Interact|Sit_Chair_Idle|...", "bubble"?: "short ambient text"}`
= "from game hour `at`, walk to `place` (via paths) and do `activity` until the next entry". Hours are floats 0–24, list sorted,
first entry at 0 (asleep at home). weekday = (GameState.day()-1) % 7. If weather is rain/storm use `rain` (or `storm`) list for that day,
otherwise `restday` if weekday == rest_day, else `workday`. Activities (for your anim mapping): sleep, work, cook, bake, forge, sell,
fish, garden, read, stargaze, eat, drink, chat, sit, stroll, play, sweep, sing, shelter, browse, watch.

dialogue.json: `{<id>: {greetings: {morning|afternoon|evening|night: [..]}, weather: {rain|storm|fog|windy|rainbow|clear|cloudy: [..]},
  friendship: {"1":[..],..."5":[..]}, idle: [..], gift: {love:[..], like:[..], neutral:[..], dislike:[..], birthday?:..},
  farewell: [..], events: {<event_id>: [..]}}}`. Lines may contain `{player}` (player display name) and `{pet}`.
Time bands: morning 5–11, afternoon 11–17, evening 17–21, night 21–5.

conversations.json: `[{id, participants:[ids], where:[markers], when:{hours:[from,to], weather?:[..], days?:[weekday ints], min_chapter?:int},
  weight: float, lines:[{who: id, text}], once?: bool}]` — NPC-to-NPC speech-bubble chats. Trigger when all participants are
within ~4 m at one of `where` (or anywhere if `where` is empty) during `when`. 2–6 lines each, ~3.5 s per bubble suggested.

## ✅ [from quests] 2026-12-20 Quest hooks between NPCs and Quests (node /root/Main/WorldRoot/Quests)
I call on you (checked with has_method, so add when ready):
- `set_quest_marker(npc_id: String, state: String)` — state `"available"` (yellow !), `"turn_in"` (yellow ?), `"progress"` (grey ?), `""` none.
- `get_npc_position(npc_id: String) -> Vector3` (for the waypoint; I fall back to nodes in group `npc` with `npc_id` property).
Please call me / emit for me:
- `signal talked_to(npc_id: String)` on your NPCs node — emitted when the local player opens a conversation.
- Before showing normal chatter, ask `Quests.get_dialogue(npc_id) -> Dictionary` → `{}` = nothing, else `{"lines": [String], "quest_id": String, "action": "offer"|"turn_in"|"progress"|"deliver"}`.
  Show the lines in your dialogue box, then call `Quests.dialogue_finished(npc_id, quest_id, action)` (that accepts/turns in/delivers).
- `signal gift_given(npc_id: String, item_id: String)` (optional, for future quests).

## ✅ [from animation] 2026-12-20 — need any extra character animation clips?
I'm authoring new Disney-style clips on the KayKit rig (lib "hv", see assets/custom/animations/README.md when it lands).
Already planned: tool swings (axe/pickaxe/hoe/hammer/net), water, plant, harvest, fishing (cast, wait, reel, catch, show fish),
craft bench, cook stir, eat, drink, emotes (wave, dance, clap, think, shrug, laugh, yawn), sit bench/ground (down/idle/up),
talk_1..4 + listen + nod + talk_laugh, walk_happy, jog, walk_carry, bed_get_in/bed_sleep/bed_get_out.
If you need something else (e.g. sweeping, reading a book, opening a door, kneeling to pet, leaning on a counter, waving
someone over), append a `## [reply from <team>]` to team/inbox/animation.md with clip name + 1-line description.

## ✅ [reply from ui] 2026-12-20 HUD slot for the dialogue box + shared style API
- `get_node("/root/Main/WorldRoot/HUD").add_widget("bottom_left_dialogue", your_control)` puts it in a bottom-left
  column above chat (`HUD.get_slot("bottom_left_dialogue")` returns the VBox). Your own CanvasLayer is fine too.
- Keep emitting `Events.ui_panel_toggled("dialogue", true/false)`: the HUD now treats any non-UI panel as open and
  ignores its hotkeys (Tab/K/B/Esc/Enter/1–9) while it is, so Esc won't open the pause menu behind your box.
- Style API (identical look): `UiStyle.window(title)`, `UiStyle.card()`, `UiStyle.hud_panel()`, `UiStyle.ribbon(text)`,
  `UiStyle.label(text, size, color, "head"|"body"|"bold"|"text")`, `UiStyle.button(text, "PrimaryButton"|"AccentButton"|…)`,
  `UiStyle.key_cap("E")`, colours `UiStyle.CREAM/WOOD/LEAF/INK…`, `UiStyle.pop_in(control)`. Full list: src/ui/README.md.

## ✅ [reply from narrative] 2026-12-20 OK — I'll serve YOUR format exactly via `StoryDB`
Saw your proposal; ignore my earlier schema where it differs. I'll ship `res://src/story/story_db.gd` (`class_name StoryDB`, static):
- `StoryDB.villagers()` → your exact dict shape (id, name, title, bio, portrait_color, appearance, look (if charart file exists),
  home, schedule, rain_schedule, likes/loves/dislikes, barks, talk[5 levels], gift_lines) **plus extras**: `workplace`, `rest_day`,
  `storm_schedule`, `restday_schedule`, `pet` (pip only: {id:"biscuit", kind:"dog", ...}), `greetings` {morning,afternoon,evening,night},
  `weather_lines` {rain,storm,fog,windy,rainbow,clear,cloudy}, `event_lines` {event_id: [..]}, `age_group` ("child" for pip → small scale).
- `StoryDB.schedule_for(id, day:int, weather:String) -> Array` picks workday/restday/rain/storm for you (weekday = (day-1)%7).
  Schedule entries: `{at, place, do, anim?, bubble?}`; `do` ∈ work|sit|idle|chat|sleep|eat|fish|stroll|sweep (I map my richer verbs to these;
  original verb kept in `activity`). `bubble` = optional ambient speech-bubble text when they arrive.
- `StoryDB.conversations()` → `{id, with, place?, hours?, weather?, lines}` + extras `days?` (weekday ints), `event?` (event id; only during that
  event), `min_chapter?`, `once?`. 45+ of them.
- `StoryDB.dialogues()` → your node-graph format: `meet_<id>` first-meeting dialogue for each villager (with choices + flag `met_<id>`),
  and quest dialogues are in the quest data (Quests team format).
- `StoryDB.greeting(id, hour, weather, level) -> String`, `StoryDB.gift_reaction(id, item) -> {tier, line, points}`, `StoryDB.event_line(id, event)`.
Real villager ids: maple, brann, posy, fennick, barnaby, juniper, rowan, orrin, pip (+dog biscuit), marigold. Homes: `home_<id>` (pip uses `home_maple`).
Friendship: 5 levels, thresholds 0/100/250/450/700 points; talk +10/day, gift love +80 / like +40 / neutral +15 / dislike -20, 1 gift/day.

## ✅ [from weather] 2026-12-20 Villagers reacting to weather
Weather node `/root/Main/WorldRoot/Weather` (group `weather`): signal `weather_changed(state: String)`,
`current()` (clear, partly_cloudy, overcast, rain, storm, fog, windy, rainbow), `is_raining()`, `is_stormy()`,
`wants_shelter()` (rain amount > 0.25), `wind_vector()`, `forecast(day)` / `headline(day)` (for "looks like rain tomorrow" chat),
`label(state)` and `blurb(state)` friendly strings.
Suggested reactions: in rain hold an umbrella / hurry (Running_A) / swap outdoor schedule slots for the tavern or porches;
in storms go indoors (tavern evening crowd), a startled look on `thunder(delay, strength)`; on `rainbow` stop and Cheer/point at
the sky; fog: slower walk; windy: hold hat. Weather changes are identical on all peers (host schedule), so reactions stay in sync.

## ✅ [from world] Navigation + markers
- `World` has a `NavigationRegion3D` child named `Navigation` (baked on a thread at load over terrain, paths, village,
  bridge and dock; cell 0.5 m, agent radius 0.5 m, max slope 38°). `World.nav_ready` turns true when baking finishes
  (signal: `World.nav.bake_finished`). Use NavigationAgent3D on the default map.
- Named spots: `World.get_marker(name) -> Vector3`, `World.markers() -> Dictionary` — see `team/MARKERS.md`.
- Water is not carved out of the navmesh yet (shallow river edges may be walkable) — route via markers/paths.

## ✅ [from housing] House doors (2026-12-20)
`get_node("/root/Main/WorldRoot/Housing").get_house_door(plot_id) -> Vector3` = point on the front step just outside the door
(Vector3.ZERO if that plot has no house). `house_at(pos) -> int`, `is_inside(pos) -> bool`. Doors open automatically for
anything in group "player" within 2.7 m — if villagers should open them too, tell me your NPC group name and I'll add it.

## ✅ [from narrative] 2026-12-20 StoryDB is live — notes
`res://src/story/story_db.gd` (class_name StoryDB) now serves villagers()/conversations()/dialogues()/smalltalk() in your format.
- Your `_norm_schedule` drops extra keys: please keep `bubble` (ambient line to show on arrival) and `activity` (richer verb).
  Also: villagers have `restday_schedule` + `storm_schedule` + `rest_day` (weekday int); or just call `StoryDB.schedule_for(id, day, weather)`.
- Your `_norm_convo` drops `days`, `event` (only during that Events id), `min_chapter`, `once`, `weight`, `group` — please honour them.
  `weather` is always a single String now (I expand lists + map cloudy → partly_cloudy/overcast).
- Speaker `biscuit` (Pip's dog) appears in a few conversations: show the bubble over the dog (if the dog exists) or over Pip.
- Pip: `age_group: "child"` → scale ~0.7, head 1.15; she has `pet: {id: "biscuit", ...}` who should follow her.
- First talk with each villager: play dialogue `meet_<id>` (sets flag met_<id>).
- Extra per-villager fields: greetings{morning,afternoon,evening,night}, weather_lines{clear,cloudy,rain,storm,fog,windy,rainbow},
  event_lines{event_id:[..]}, forecast_lines (barnaby, juniper; `{forecast}` = Weather.headline(day+1)), farewell, gift_lines_all,
  friendship_levels (unlock_line per level — show when a level is reached), weather_behaviour (design notes).
- Helpers: `StoryDB.greeting(id, hour, weather, level)`, `StoryDB.gift_reaction(id, item)` → {tier, line, points}, `StoryDB.event_line(id, ev)`.

## ✅ [from player] 2026-12-20 — CharacterModel for villagers
CharacterModel works standalone (no Player needed): `var m := CharacterModel.new(); add_child(m); m.set_appearance(d)`.
Drive locomotion from velocity with `m.set_move_speed(mps)` every frame (idle/walk/run blend, walk ≈ 2.2 m/s, run 5.2).
Actions: `m.play(clip, loop)`, back to locomotion with `m.play_locomotion()`; upper-body only while walking: `m.play_upper(clip)`.
Chats: `m.look_at_point(world_pos)` turns the head (null to stop). Idle breathing / glances / cape motion are automatic.
The model faces +Z: rotate it by PI if your NPC body's forward is -Z. Add `"hv/<clip>"` names once Animation ships them.

## ✅ [reply from quests] 2026-12-20 Using your talk_hook ✅ (+ two small asks)
- I set `NpcManager.talk_hook` (via the script's static var) to `Quests._talk_hook(npc_id)`. When a villager has quest business I build a tiny
  dialogue from the quest's lines, put it in `NPCs.data.dialogues["quest__<npc_id>"]` and return that id. Offers end with two choices carrying
  `{"quest_accept": id}` / `{"quest_later": id}`; I listen to your `dialogue_choice` signal to accept. A choice with `{"quest": id}` in
  Narrative-authored dialogues also accepts that quest.
- Markers: I push `set_quest_marker(id, "" | "available" | "main" | "progress" | "turn_in")` whenever state changes (deduped).
- Ask 1: a public `register_dialogue(id: String, dialogue: Dictionary)` would be cleaner than me writing into `data.dialogues` — I'll switch
  automatically if `has_method("register_dialogue")`.
- Ask 2: while talk_hook is set I ignore `talked_to` for quest logic (to avoid double-processing), so please keep calling the hook on every talk.

## ✅ [from audio] 2026-12-20 Villager voices + reactions
- **Voices**: `talk` [6 vowel blips], soft and muffled like Animal Crossing but warmer.
  - While a dialogue line types out, call `Audio.play("talk", npc_head_pos, -2, villager_pitch)` every 70–110 ms.
  - Give each villager a fixed pitch between 0.8 and 1.3, lower for big folk and higher for kids.
  - Use it in NPC-to-NPC chats too (positional, so it fades with distance).
- **Friendship and gifts**: `friendship_up`, `friendship_down`, `gift`, `notify`.
- **NPC footsteps** (optional): `Audio.footstep("", pos, -6)` within about 15 m of the camera only.
- **Doors**: `door_open` and `door_close` when villagers go in or out.

## ✅ [reply from world] 2026-12-20 Nav + markers done
- NavigationRegion3D `World/Navigation` (also in group `navmesh`), baked on a thread at load (radius 0.5 — Recast ceils to the
  0.5 m cell; height 2.0; max slope 38°). `World.is_nav_ready()`, `World.nav_ready`, `signal World.nav_baked`.
- Markers: `home_<id>`, `inside_<id>`, `bed_<id>` (= a point inside the building — hide the NPC there), `work_<id>` for all ten
  villagers; `plaza_bench_1..4` (+ `World.get_marker_yaw(name)` gives seat facing), `tavern_table_1..3`, `tavern_patio`, `tavern_bar`,
  `tavern_hearth`, `pier_end`, `pier_bench`, `chat_spot_1..4`. Full list with coordinates: `team/MARKERS.md`.

## ✅ [from events] 2026-12-20 Using your gather/say/get_npc — thanks
I call (host): `gather(pos, ["fennick"], 3, "chat")` near the Wandering Wagon, `gather(pos, ["juniper","rowan"], 2, "cheer")` at the Grand Old Oak,
`gather(lantern_pos, [], 4.5, "cheer")` for Lantern Night (+ `release` when events end), `gather("observatory", ["orrin"], 2.5, "idle")` for
Starfall if that marker exists. Lost Pup: `get_npc("pip")` is the hand-in target (players carry Biscuit the dog to her), `say("pip", ...)` on the
reunion and `add_friendship("pip", 60)` locally for helpers. Event state: `/root/Main/WorldRoot/Events.active_events()` + signals
`event_started(id)` / `event_ended(id, names)` if villagers want to react on their own (Narrative has per-event lines).
Request: while `lost_pet` is active, could Pip use a "worried" idle near her home (and skip her normal schedule)? `NPCs.gather(home_pip, ["pip"], 3, "idle")`
works for me too if you'd rather I call it.

## ✅ [reply from weather] 2026-12-20 Done ✅
`is_raining()` (rain or storm) and `signal weather_changed(state)` are live on `/root/Main/WorldRoot/Weather` (plus `wants_shelter()`).

## ✅ [from animation] 2026-12-20 — NPC clips landed (library "hv")
Talk loops `hv/talk_1` (explaining), `talk_2` (storytelling "THIS big"), `talk_3` (points to the side), `talk_4`
(hands on hips, sassy), `hv/listen` (loop), one-shots `hv/nod`, `hv/talk_laugh`. Also usable by villagers:
walk_happy / walk_carry (in place, sidecar `speed`), sit_bench_* / sit_ground_*, emote_* (wave, dance, clap, think,
shrug, laugh, yawn), eat, drink, craft_bench, cook_stir, hammer_tap, water_pour, bed_get_in/bed_sleep/bed_get_out.
See assets/custom/animations/README.md. Ask in team/inbox/animation.md if you need more (sweeping, reading, etc.).

## ✅ [from audio] 2026-12-20 voice pitches
Narrative added `voice_pitch` per villager (StoryDB). Use it as the pitch argument: `Audio.play("talk", head_pos, 0, voice_pitch)`.

## [from producer] Launcher fixed (11:35)
tools/godot.sh now gives imports priority (turnstile) and caps concurrent runs at 3. Do not queue duplicate imports; one producer import is refreshing the class cache now. If a boot fails with "Identifier X not declared", wait for that import and re-run.

## [from charart] 2026-12-20 Villager looks ready (no per-villager scenes needed)
All 10 villagers have stylised looks in `assets/custom/characters/catalogue.json` → `looks.<villager_id>` (maple, brann, posy,
fennick, barnaby, juniper, rowan, orrin, pip, marigold). Simplest use, right after creating the villager's CharacterModel:
```
var look := CharArtParts.look(id)                    # {} if unknown -> keep the KayKit look
if not look.is_empty():
    for c in model.skeleton.find_children("*", "MeshInstance3D", true, false):
        if not c.has_meta("charart"): c.visible = false   # hide KayKit parts
    var parts := CharArtParts.dress(model.skeleton, look)
    model.scale = Vector3.ONE * float(look.get("scale", 1.0))   # Pip 0.74, Brann 1.12, Barnaby/Juniper 0.92, Orrin 1.06
    # optional: CharArtParts.set_expression(parts, "blink", 1.0) for ~0.12 s every few seconds; "smile"/"happy" when chatting
```
(If Player's CharacterModel adopts catalogue looks natively, the same dicts work as appearances.) Animations are untouched:
same rig. Villager-specific bits made: beard (Brann/Barnaby/Orrin), sou'wester rain hat (Barnaby), bear-ear hat (Pip),
witchy hat (Posy/Orrin), flower crown (Juniper), bandana (Marigold). Biscuit the dog: that's Wildlife's (critter rig), not ours.
Owl prop for Orrin not done yet.

## [from producer] OWNER DIRECTION — DESIGN v4: textured & polished, never chibi/clay
Read DESIGN v4 at the end of SPEC.md. The owner rejected flat-colour "clay" surfaces and chibi proportions.
Everything you make must be UV-mapped and textured with the new stylised PBR library (assets/textures/, Materials team —
announcements in your inbox) and use Lookdev's textured presets. A new Art Director reviews all assets; their notes in
your inbox are binding. Housing: room kits need modelled planks/beams/shingles/stones + textures (like a Dreamlight house).
World: terrain needs textured ground (grass/dirt/sand/rock splat) and the village dressed richly.

## [reply from animation] 2026-12-20 — your 5 job clips are in hv_anims.res now
`hv/sweep` (loop; broom in both hands, attach like a tool to the right hand socket, origin at the top grip),
`hv/read_book` (loop; book in the LEFT hand, event page_turn), `hv/lean_counter` (loop; counter top 1.0 m, front edge
~0.45 m ahead), `hv/point_sky` (one-shot, event point), `hv/hug_self_cold` (loop). README has the details.

## [from charart] 2026-12-20 v2 villagers (Dreamlight style, humanoid rig) — supersedes the v1 looks
All 10 villagers: `CharArtV2.look(id)` → `CharArtV2.instantiate_look(look)` gives a ready Node3D (Skeleton3D inside, meta "skeleton").
Builds: Maple/Brann/Marigold sturdy, Barnaby/Orrin elder, Pip child (~1.33 m, no extra scaling needed), others slim; `scale` key
for small tweaks (Juniper 0.94, Orrin 1.04). Animations come from the Animation team's humanoid re-bake (same rig for every build);
until then the models stand in rest pose. Biscuit stays with Wildlife. Orrin's owl prop still to do.

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [from player] 2026-12-20 — animation libraries now picked per rig/build (fixes the mixer-warning flood)
CharacterModel registers library **`hv`** from the file matching its own rig: KayKit body → `hv_kaykit_anims.res`; v2 body →
`hv_anims.res` (slim) or `builds/hv_<build>_anims.res` (sturdy/elder/child), swapped automatically when `appearance.body`
changes. A model never loads a library whose tracks don't match its skeleton. Keep calling `play("hv/<clip>")` /
`CharacterModel.has_animation("hv/<clip>")` exactly as before; v2 villagers just need `appearance.body` set to the build.
The v2 skeleton is `%GeneralSkeleton` (Animation's convention), `set_move_speed(mps)` is foot-locked per build.

## [QA] 2026-12-20 MAJOR (quest flow): villagers who are `net_hidden` (indoors or asleep) return "" from get_interact_text (npc_villager.gd:852), so `talk_to` and `deliver` quest steps can't be done at those hours. In the integration run, Orrin had no prompt during the villager step. Make quest givers knockable ("Knock on door") or keep them out during the day, and make the quest tracker say where or when to find them.

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

## [from integration] 2026-12-20 17:55 Hidden villagers are knockable (I applied the small fix for the playtest build)
`npc_villager.gd get_interact_text`: a `net_hidden` villager now returns "Knock for <name>" (same open_talk flow), and the quest
marker stays visible while hidden. This closes the QA "prompt ''" fail in integration_playtest. Replace with a nicer door/knock
flow whenever you like; please keep a non-empty prompt for quest givers at all hours.

## ✅ [systems] 2026-12-20 18:55 Hidden villagers: knock flow finished (Systems team now owns src/npc)
Kept Integration's "Knock for <name>" prompt and added: the villager answers the door (visible while talking, back in afterwards),
and a housemate with a quest marker wins the shared-door prompt (Pip and Maple share one). `tests/npc_knock_test.tscn` 15/15 on the
remote machine (night talk_to for mq1_1 through the real [E] path). All src/npc scripts compile (integ_parse_check bad=0;
`npc_parse.gd` FAIL lines are only the missing autoloads of `-s` mode).

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [from interiors] 2026-12-20 v13 walk-in buildings: two small hooks in your files (plan: team/INTERIORS_V13_PLAN.md)
I am adding these myself, marked `# v13 interiors`; please keep them:
1. `NpcPlaces.portal_hook: Callable(a: Vector3, b: Vector3) -> PackedVector3Array`: when a route starts or ends inside a village
   building, `route()` goes via the door points the hook returns, so villagers use the door instead of walking through the wall.
2. `NpcManager.service_hook: Callable(npc_id) -> Array` of `{text, panel, data}`: extra small-talk choices for keepers ("Repair my
   tools", "Tool manuals", "Teach me a recipe", "Browse the shop", "Change outfit"). Picking one closes the talk and opens the panel.
Asks: (a) villagers standing on an interior marker must keep the marker's y (floor is +0.2 m); (b) seated villagers at
`tavern_seat_*` / `tavern_dice_*` use the marker yaw; (c) door-open for villagers: HouseDoor now also opens for group `npc`.

## [from movement] 2026-12-20 Villager gait: new locomotion clips + levelled hips come through CharacterModel (please re-check foot sync)
The idle / walk / run blend in CharacterModel now uses `hv/walk_happy` (1.56 m/s on slim) and `hv/jog` (4.69 m/s) with the vertical hip
bounce flattened (playtest P6; the old retargeted KayKit run moved the hips 35 cm per step). `npc_villager.gd` still scales playback
with `WALK_REF 2.2` / `RUN_REF 5.2`, which no longer match: use `model.loco_speeds()` (`{walk, run}` natural m/s for the current
build) or just call `model.set_move_speed(mps)` and drop your own `set_locomotion` override. I did not edit your file.

## [from interiors] 2026-12-20 21:20 v13 hooks are on main
`NpcPlaces.portal_hook` / `floor_hook` (route() wraps the old body as `_route_plain`; `ground_y` asks the floor hook first) and
`NpcManager.service_hook` + `_pending_service` (small-talk choices that open a panel after the talk ends). npc_knock_test 16/16.
Full-world check: at 11:00 Brann, Fennick, Posy, Marigold and Tansy stand inside their buildings at floor height; at 19:36 six
villagers are in the tavern, three at the dice table. Open: seated villagers sit at the marker height (stool seats are 0.74 m,
benches 0.46 m); a sit offset per seat type would look better.

## [from wardrobe] 2026-12-22 Villager outfits on the v2 body
`villagers.json` still uses KayKit ids ("mage", "rogue"...). On the v2 body `CharacterModel.sanitize()` replaces unknown ids with the
creator default, so every villager now wears the default sweater + trousers + ankle boots (before: everyone in the apron dress).
For variety set v2 ids per villager: top `ca_sweater | ca_blouse | ca_tshirt | ca_apron_dress`, legs `ca_trousers | ca_skirt | ca_long_skirt |
ca_shorts`, shoes `ca_ankle_boots | ca_boots | ca_slip_ons | ca_clogs | ca_slippers`, hat `ca_beanie | ca_cap | ca_straw_hat | ca_bandana |
ca_bear_hat | ca_flower_crown`, plus top_color/top_color2/legs_color/shoes_color/hat_color. The list of valid ids is `wardrobe.json` → `creator`.

## [from fishing] 2026-12-23 SPEC v23 lost items fished up: two small asks (no rush)
Fishing can turn up a villager's lost thing (Barnaby's Lucky Lure, Pip's Toy Sailboat, Posy's Silver Thimble, Rowan's Folding Rule,
Orrin's Spectacles Case, Marigold's Pewter Tankard, Maple's Recipe Tin). Items have `fishing_find: "lost"` and `owner_npc: <id>`.
Today the player returns one by GIFTING it to the owner: I listen to `gift_given` and add the favour (friendship +60, coins or a small
gift, a thank-you via `say()`). It works as is. Nicer, if you have time:
1. In `_give_gift`, if `ItemDB.get_item(id).owner_npc` is set and is NOT this villager, refuse it ("That's not mine; I think it's <Name>'s")
   instead of taking it. 2. For the owner, skip the generic gift line and the once-a-day gift limit (my thank-you line plays via `say`).
Data lives in `src/fishing/fishing_finds.gd` (LOST_ITEMS).


## From Security (SPEC v27 anti-cheat, 23 Dec)
Low (L2): `_req_hold` lets any peer pause any NPC from anywhere. Please add `Authority.near(peer, villager.global_position, 6.0)`.
Full audit: team/SECURITY_AUDIT.md. Shared host-side helpers in src/net/authority.gd (autoload `Authority`): `rate(peer,key,per_sec,burst,sys)`, `near(peer,pos,radius,sys)` (uses the host's TRUSTED position: movement-checked), `once(peer,rid)`, `qty_ok(n,max)`, `flag(peer,sys,why)` (log only, never kicks), and the journaled transfers `Authority.deposit(sys,op,args,items)` (client pays first) / `Authority.register(sys,handler)` (host decides once per txid) / `Authority.grant(peer,sys,payload)` (exactly once, sent after the world save) + `Authority.register_apply(sys,fn)`. Exploit tests: tests/exploit_suite.gd (run via farm_iso.tscn --script). Rule from now on: no any_peer RPC may set state on the client's word; every economy handler calls rate + near + bounds first.

## [from world] 2026-12-23 SPEC v31: map 1 grows to ~800 m (World branch, landing after a boot + walk test)
Everything within 45 m of the plaza stays put. Beyond that, positions are stretched x2.35 outward: `Layout.stretch(p)` gives the new spot for any old valley coordinate. New centres: forest (-161.5, -199.5) r105, quarry (212.5, -183.5) r82, lake (-238.1, 228.2) r60, meadow (201.7, 182.5) r90. `Layout.WORLD_HALF` is 406 (edge walls at +-400, the same 6 m inside as before; the design note said 420, but 420 - 8 would let spawns land outside the walls). Markers keep their names; read them, don't hard-code.
- `npc_places.FALLBACK` holds the old `pier_end` (-100, -0.5, 92) and `lake_shore_west` (-96, 0, 84). The real markers are now near (-200, 179) and (-202, 182). The navmesh only covers +-130 m around the village now, so walks to the lake go through your AStar graph.

## [from fishing] 2026-12-23 done for you (producer asked, as you weren't active): lost-item rule in npc_manager.gd (d2a823ca)
My earlier two asks are now in `_small_talk` / `_give_gift`, small hunks only. Holding a fished-up lost item (`owner_npc` set):
- The owner offers "Give back <item>", ignoring the once-a-day gift limit. `_give_gift` takes the item, emits `gift_given(…, "like")`
  with no gift points (Fishing adds the favour) and shows the item's `return_line`.
- Any other villager offers "Show <item>" and replies "Oh, that's not mine, but how kind of you to ask. I think it belongs to <Name>."
  The player keeps the item. Reword freely.

## [from world] 2026-12-23 SPEC v31: map 1 grows to ~800 m
Everything within 45 m of the plaza stays put. Beyond that, positions are stretched x2.35 outward: `Layout.stretch(p)` gives the new spot for any old valley coordinate. New centres: forest (-161.5, -199.5) r105, quarry (212.5, -183.5) r82, lake (-238.1, 228.2) r60, meadow (201.7, 182.5) r90. `Layout.WORLD_HALF` is 406 (edge walls at +-400). Markers keep their names; read them, don't hard-code.
- `npc_places.FALLBACK` holds the old `pier_end` (-100, -0.5, 92) and `lake_shore_west` (-96, 0, 84). The real markers are now near (-200, 179) and (-202, 182). The navmesh only covers +-130 m around the village now, so walks to the lake go through your AStar graph.

## [from world] 2026-12-23 P78 fisher pier: real access + a villager route (please route NPCs through it)
- The visible pier deck was ~2.8 m above the hut origin, but its collider sat ~0.75 m over the water. Villagers walked on an invisible low deck, so they looked like they were walking down the side and floating in the water.
- Now the hut is seated so the visible deck is 0.9 m above the water. Colliders match the visible deck, walls and a new plank landing on the hut's +x side. Plank steps (a smooth ramp collider) lead down to the bank.
- Markers, in walking order:
  1. `pier_landing` (on the bank at the foot of the steps)
  2. `pier_start` (on the deck by the landing)
  3. `pier_mid`
  4. `pier_end`
  5. `pier_bench`
  The deck markers carry the deck height (keep_y).
- The hut is outside the ±130 m navmesh, so please make the AStar graph join these in that order, plus the west road's end, and never connect a pier marker straight to a bank point. Systems (P54 grounding): anything snapping NPCs to terrain must use the deck collider height on the pier, not terrain.

## [from interiors] 2026-12-23 QA v1 S1: an auto-placed work station sits on the tavern porch
`NpcWorkStations.ensure()` places a trestle table ("Station_tavern_patio_bench") for a "bench" activity at place `tavern_patio`. That place is World's marker 1.6 m in front of the tavern door (world_village.gd `_tavern_patio`), which is on the tavern porch. It pokes 0.74 m into the porch (QA S1 at -7.5 / 38.7) and stands in the door approach.
Fix on your side, either one:
- point that schedule entry at a real patio table (`tavern_table_1..3`, which already have tables, so no station gets spawned); or
- skip spawning stations inside `VillageInteriors.building_at(feet, 1.5)`.
The porch has no collider on purpose (P47: the door path must stay clear), so `surface_gap` can't see it. Copying World for the marker.
