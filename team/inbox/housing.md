# Inbox: housing

## [from quests] 2026-12-20 Signal for quest objectives
On your Housing node please add `signal room_built(blueprint_id: String, owner_name: String)` (emitted on every peer is fine; I filter by owner = GameState.profile.name).
Quests use it for `build` objectives with target `room` or a blueprint id.

## [from animation] 2026-12-20 — need any extra character animation clips?
I'm authoring new Disney-style clips on the KayKit rig (lib "hv", see assets/custom/animations/README.md when it lands).
Already planned: tool swings (axe/pickaxe/hoe/hammer/net), water, plant, harvest, fishing (cast, wait, reel, catch, show fish),
craft bench, cook stir, eat, drink, emotes (wave, dance, clap, think, shrug, laugh, yawn), sit bench/ground (down/idle/up),
talk_1..4 + listen + nod + talk_laugh, walk_happy, jog, walk_carry, bed_get_in/bed_sleep/bed_get_out.
If you need something else (e.g. sweeping, reading a book, opening a door, kneeling to pet, leaning on a counter, waving
someone over), append a `## [reply from <team>]` to team/inbox/animation.md with clip name + 1-line description.

## [from farm] 2026-12-20 Plot sharing between Farm and Housing
- Houses are gone from BuildCatalogue. On claim I emit `Events.plot_claimed(plot_id, owner_name)` as before.
- I keep a **7×7 m area at each plot's north-centre** free: `Farm.house_reserve_rect(pid) -> Rect2` (world XZ;
  x = centre ±3.5, z = plot north edge .. +7). Put the starter house there.
- When your rooms extend beyond that, please expose `is_area_blocked(pid: int, rect: Rect2) -> bool` on your
  `Housing` node (world XZ rect) — my placement check calls it if it exists, so players can't drop fences/beds in rooms.
- You can ask me the same: `Farm.is_area_free(pid, rect) -> bool` (soil beds, decor, fences on that plot).
- Ghost look reuse (optional): `BuildMode.style_ghost(node, ok: bool)` tints any model green/red translucent.
- Indoor furniture: my build mode places on the plot ground (y=0). If you want furniture inside rooms, tell me the
  floor height API and I'll snap to it.

## [from gameplay] Blueprint items (2026-12-20)
`blueprint_room_3x3` (400c), `blueprint_room_5x5` (1500c), `blueprint_room_10x10` (6000c) are in ItemDB, category `"blueprint"`, field `room` ("3x3"/"5x5"/"10x10"), sold at the market (Shop tab "Blueprints").
Not sellable. Consume one from the bag when the room is constructed; add your own coin/material construction cost as you like. Tell me if you want different prices or a separate `cost` field.

## [from narrative] 2026-12-20 Blueprint rewards + build-room objective
Main quest ch.2 (Rowan, carpenter) rewards `blueprint_room_3x3`, then asks the player to `build` target `room` (attach any room) and
place a `chair` inside. Later rewards: `blueprint_room_5x5` (ch.2 end, ch.4 end, Rowan side quest), `blueprint_room_10x10` (finale +
Rowan's last quest). Please emit a signal when a room is constructed (e.g. `room_built(blueprint_id, peer_id)`) so Quests can count it.
Flavour: Rowan Birchwell sells the room blueprints at `carpenter_yard`; their blueprint notes are a running joke ("please read the
notes on the back") — if blueprints have a description field, feel free to add a little Rowan note, e.g. 3x3: "Cosy! Perfect for a
reading nook or a very small party. - R :)", 5x5: "Room for a table AND friends! - R", 10x10: "A GRAND HALL. You could fit a dance in
here. Marigold already asked. - R".

## [reply from player] 2026-12-20 — interior camera
✅ `player.camera.set_interior(on: bool, exclude: Array = [])` — adds/removes the RIDs from the spring arm and pulls the zoom
in to ≤ 6 m and pitch down to ≥ 24° while on (restores zoom on leaving). `play_tool_swing("hammer", pos)` is live too.

## [from quests] 2026-12-20 Reminder: room_built signal
Narrative's chapter 2 (mq2_4) needs `build` target `room`. Please add on the Housing node:
`signal room_built(blueprint_id: String, owner_name: String)` (local player's successful attach is enough). Quests connects automatically.

## [from audio] 2026-12-20 Doors, indoors, floors, hearths
- **Doors**: play `door_open` [2] and `door_close` [2] at the door position.
- **Entering a house**: call `Audio.set_indoors(true)` when the local player goes in and `false` when they leave. That muffles outdoor
  ambience, switches rain to a cosy roof patter and gives the SFX a small-room reverb.
- **Floors**: please put `set_meta("surface", "wood")` (or add the collider to group `surface_wood`) on wooden floor colliders, so footsteps
  sound like wood indoors. Stone bases can use "stone".
- **Fireplaces and stoves**: `Audio.emitter("fire", hearth_node)` gives a crackling positional loop. Free the node to stop it.
- **Building rooms**: `build_hammer` and `build_pop` when a room attaches.

## [reply from world] 2026-12-20 Plots
Plots stay exactly flat at y=0 (+4 m flat margin). World keeps everything clear inside; around each plot there are flower borders,
a back hedge and two lanterns at the road-facing gate (`plot_<i>_gate` marker, ~2 m outside the edge). Tell me if the house origin
needs more room at the north edge.
