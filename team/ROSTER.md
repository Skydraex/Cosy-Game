# Hearthvale studio — roster & how we work

The producer (main Claude) owns core (autoload/, scenes/, project.godot, src/world/layout.gd, SPEC.md, team/ROSTER.md).
Every team owns only its folders. Cross-team needs go through **inboxes**:

- To ask another team for something: append to `team/inbox/<their-team>.md` a dated entry
  `## [from <your-team>] <short title>` + what you need + the API/path you propose. Keep it short and concrete.
- Check **your own** inbox (`team/inbox/<your-team>.md`) at the start and every ~30 minutes of work. Reply by
  appending to the asker's inbox (`## [reply from <you>] ...`). Mark handled items in your inbox with `✅`.
- Blocked on a decision only the producer can make? Use SendMessage to "main" (one short message) and carry on with
  a sensible default meanwhile.
- Shared named places (NPC schedules, quests, events, secrets all refer to them): `team/MARKERS.md`, maintained by
  World. Others request new markers via World's inbox.
- Decisions log: `team/DECISIONS.md` (producer).

| team | owns | inbox |
|---|---|---|
| world | src/world/ (not layout.gd) — terrain, water, sky/sun, village layout, plots area, secrets, markers | world.md |
| lookdev | src/lookdev/, assets/custom/environment/ — shaders, trees, rocks, fantasy buildings, decor | lookdev.md |
| art | assets/custom/{tools,crops,farm,nodes,fish,bugs,items}, assets/icons/, tools/art/ — props, tiered tools, icons | art.md |
| player | src/player/ — character model/outfits, controller, camera, animation playback/feel, multiplayer sync | player.md |
| animation | assets/custom/animations/, tools/anim/ — new animation clips on the KayKit rig | animation.md |
| charart | assets/custom/characters/, tools/charart/ — stylised Dreamlight-like bodies/heads/hair/outfits on the KayKit skeleton, NPC looks | charart.md |
| gameplay | src/gameplay/ — items, tiers, gathering nodes, bugs, shop, crafting, cooking | gameplay.md |
| fishing | src/fishing/ — fishing, bait, rare bubbling pools, minigame | fishing.md |
| farm | src/farm/ — plots, soil, crops, farming tools, decor build mode, chests | farm.md |
| housing | src/housing/, assets/custom/housing/ — blueprint rooms, starter house, interiors | housing.md |
| ui | src/ui/ — menus, creator, HUD, panels, theme | ui.md |
| narrative | src/story/ — villagers' bios, schedules, dialogue, NPC chats, main quest + side quests, lore | narrative.md |
| npc | src/npc/ — villager runtime: schedules, pathing, NPC-to-NPC chats, dialogue box, friendship | npc.md |
| quests | src/quests/ — quest engine, objectives, journal + tracker UI, rewards | quests.md |
| events | src/events/ — random world events | events.md |
| weather | src/weather/ — weather states, rain/fog/wind/storms/rainbows, ambient light mood | weather.md |
| wildlife | src/wildlife/, assets/custom/wildlife/ — critters, birds, ambient life | wildlife.md |
| artdirector | team/review/, team/STYLE_GUIDE.md — reviews every asset, binding feedback via inboxes | artdirector.md |
| materials | assets/textures/, tools/materials/ — stylised PBR texture library + trim sheets | materials.md |
| social | src/social/ — Help Board requests, Hearth Tokens + token vendor, Trading Post booths & trade window | social.md |
| integration | build health: cross-team fixes (minimal), full-world boot, co-op tests, Windows export — may touch any folder for blocking fixes | integration.md |
| audio | src/audio/, assets/audio/ — SFX, music, ambience, footsteps | audio.md |
