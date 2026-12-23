# Owner playtest feedback, build v0.1 (20 Dec 19:38) — every item needs an owner and a fix in v0.2
Screenshots: team/review/playtest/v01_creator_slim_face_on_floor.png, v01_creator_sturdy_warped_waist.png
Overall: "for a first rough draft, kind of okay... needs a hell of a lot more work. I'm looking for a lot more than what it is currently." Character, movement and clothing need the biggest uplift.

| # | Issue (owner's words, condensed) | Owner team |
|---|---|---|
| P1 | SLIM body: the face mesh falls off the head and lies on the floor at the feet (eyes left floating in an empty face). Villagers walk around like this too. | Facecustom (face_style.gd rebuild) + Eye&Face |
| P2 | STURDY body: the stomach/waist of the dress is warped, pinched into itself. | Wardrobe |
| P3 | Character keeps moving in the creator preview (should hold still / gentle idle so you can see edits). | UI |
| P4 | Black lines coming from the sun and around the valley; "looks like sketches around everything". | Lookdev + World (outline/rim/shadow or sky shader artefact) |
| P5 | Lying in bed: you can move around while still lying, floating about. Moving must get you up cleanly (or be blocked). | Farm (+ Player) |
| P6 | Player movement is "way too bouncy". Wants Palia / Dreamlight Valley style: fluid, smooth, grounded. | Movement specialist (Player) |
| P7 | DESIGN CHANGE v12: plots are INSTANCED, not on the shared land. A home gate teleports you to your own plot. A board inside the plot lets you visit other players' plots (anyone on the server, and friends). | Home-plots specialist (+ Farm, Housing, World, Net) |
| P8 | Animals fine but the world is a little bare; second pass welcome. | World / Wildlife (later) |
| P9 | Hats: hair clips through them. Some hair does not cover the head: bald patches. | Hair + Wardrobe |
| P10 | Quests: after starting, getting the plot and placing the farm, no more quests load; a new player does not know what to do next. | Systems (Quests) |
| P11 | The X (close) button at the top right of panels (villager dialogue, plot permissions, most menus) does nothing; only Esc closes. | UI |
| P12 | Floating lights around the village; trading post lights meant to be on fences float in the sky. | Systems (Social site) + World |
| P13 | Two villagers chatting stand inside each other. | Systems (NPC) |
| P14 | Gazebo by the wardrobe/tailor is far too small. Its mirror reflects nothing and you can walk through it. You can walk through the Hearthlight Ledger. | World + Lookdev (scale, mirror) + Systems (ledger collision) |
| P15 | Village centre: wants a big, beautiful fountain and a really cozy feel. | World + Lookdev |
| P16 | General art uplift, especially character, movement, clothing. | all art teams |

## Second message from the owner (19:40)
Overall: "at the moment looks like a really, really bare-bones game that's made at a school, which is not what I'm looking for. I'm looking for a fully polished game at the end of all of it." Lighting "does look fine"; smoke effects "look okay". Goal: cozy, visually appealing, "a breathable area that people would like to look at".

| # | Issue | Owner team |
|---|---|---|
| P17 | Creator: the character bounces up and down (breathing idle) so much it is hard to see what you are editing. Wants it still. (Extends P3.) | UI + Movement |
| P18 | Station signs: floating text ("Cooking", "Workbench") on the front and back of signs looks bad. No floating world text; use a proper painted/carved sign with an icon, and the interact prompt only when near. | Systems (gameplay stations) + Lookdev + UI |
| P19 | SCALE: lots of things are out of proportion to the character; buildings are about the character's height, so it does not feel like walking into a real village. Buildings must read as buildings: doors taller than the 1.86 m player, upper storeys, roofs well above head height. Everything correctly scaled. | World + Lookdev (+ Housing, Props) — see team/review/ENV_BRIEF.md when it lands |
| P20 | Terrain needs a lot of work. | World |
| P21 | Grass does not look nice: very bare bones. | World + Lookdev |
| P22 | Overall polish and density: village and valley must feel lush, full and cozy, not sparse. | all environment teams |
Research note from the owner: look at how Palia and Dreamlight Valley do it — release notes, dev logs, images — as references; do not copy. (Producer: public sources only; we do not open or extract their game files.)

## Third message from the owner (19:42)
| # | Issue | Owner team |
|---|---|---|
| P23 | STUCK IN WATER: followed the Wisp Chase event wisp, it went into water, he jumped in, and the character cannot get out. Players must never get stuck: walkable shore slopes all round, swim/wade state or a depth limit, and an automatic rescue (respawn at the nearest shore after a few seconds, plus an "Unstuck" button in the Esc menu). | Movement + World + Water specialist |
| P24 | Wisp Chase path leads into water. Event paths must stay on walkable ground. | Systems (Events) |
| P25 | WATER looks bad: visible lines, "a lot of squares". Wants a MASSIVE water overhaul to a very polished look. | Water specialist (+ World, Lookdev) |
Owner decision on water (19:43): water is NOT off limits and swimming should be a feature. An **Unstuck button** is required (moves the player to the closest place they can stand). Interim rule until swimming exists: jumping or falling into deep water automatically teleports the player to the nearest shore where they can stand. Order of delivery: (1) auto-teleport to shore + Unstuck button — in v0.2; (2) proper swimming after.

## Fourth message from the owner (19:49) — gathering and fishing feel
| # | Issue | Owner team |
|---|---|---|
| P26 | Gathering and fishing animations "need a lot more work". | Skill-feel specialist |
| P27 | FISHING CATCH: no pop-up card. The character turns to face the camera holding the fish up so the player sees the actual fish model with its effects (special/rare fish recognisable by sight); when the animation ends it goes into the inventory automatically. Minigame can stay, or be made more creative and interactive. | Skill-feel specialist (+ Fishing code, Art fish models) |
| P28 | TREE CUTTING "needs a lot of work": trees must not just "bonk around a little". Proper chop reactions and a satisfying fall. | Skill-feel specialist |
| P29 | NODE HEALTH BAR: when hitting a tree/rock/etc. show a small health bar so you know how many more hits it needs; a stronger tool takes off more per hit. Revamp all gathering systems to "feel a lot more playable". | Skill-feel specialist + UI |

## v0.2 owner playtest (23 Dec 00:57)
- **P30 (LOVED, polish later):** Lantern Dice ("the flame mini-game in the tavern with the dice") — owner loves it. Later: make the game UI a lot nicer while playing, and improve the camera/view of your character during play (seated at the table, framed well). Owner: "defo some proper work to do to that later on". Owner: Interiors (Lantern Dice). Priority: after v0.2.1; keep the game rules as they are.

## v0.2.1 owner playtest (23 Dec 02:16–02:17) — telemetry session perf_20261223_021334 (RTX 3060 Ti, Ryzen 7 2700X, 16 GB, 1600x900 window, vsync on)
- **P31 (BLOCKER): can't move the camera** in v0.2.1. Camera code unchanged since v0.2 → likely PlayerCamera stays uncaptured: a panel left in _open_panels or set_locked(true) never released (new code paths: fish/bug showcase, dice seat, bed, interiors panels, telemetry?). Hotfix v0.2.1a.
- **P32: load took a lot longer.** Telemetry: world build is one ~36 s frozen frame (process_ms 36224 at t=122.9 s). v0.2 was much faster. Suspect WorldPerf tune()/merges + LOD generation at runtime. Also menu/creator had constant 50–150 ms hitches.
- **P33: in-world FPS avg 42 (min 9) on an RTX 3060 Ti at 1600x900** — CPU-bound: process_ms 20–80 ms per frame, draw calls 1–1.8k, prims 4–6 M, VRAM 1.43 GB. Needs script-side profiling (per-frame GDScript cost), not just GPU work.
- **P34: clothing clips in odd places on a new character**; satchel and accessories not wrapped around the body; the cloak's capelet/arm top looks too big and rounded — not fitted. (Owner: fine to do later.)
- **P4 still open: black lines/streaks from the sun still visible.** (Owner: fine if later.)

## v0.2.1 owner playtest, cont. (23 Dec 02:21)
- **P35: interior props and nearby exterior detail pop in.** At the bakery, the interior furniture only appears once the door is fully open, so from a few metres back you see an empty house. Outside details (buckets, roof pieces, lanterns) also only appear when the door opens, which flickers. Pitching the camera to look straight down makes them vanish, and they come back when you look forward again. Suspect WorldPerf: the furniture/door rule, proxy↔real swap and visibility ranges/AABBs. Must be seamless: no pop-in, and the camera angle must never cull nearby objects.
- **P36: speed boost when moving along building walls.** Sprinting alongside a wall (Juniper Fernsby's house; any house) speeds the player up massively. You can also clip into the greenhouse beside Juniper's house. Fix collision on all houses and props so there's no clipping and no wall-slide speed gain.
- **P37: quest won't complete.** Chapter 1 "A Spark at the Hearth" → "First Seeds": both steps are done ("Say hello to Maple at the bakery", "Till the soil and plant 4 carrots"), but the journal still shows the quest as tracking and not completed.
- **P38 (design change, SPEC v16): no world-event banners.** Events (Starfall Shower etc.) must not be announced at the top of the screen. They are world events that spawn randomly, and players tell each other ("event in grid DJ"). The map (M) needs a lettered grid overlay with coordinates so players can call out locations and flock there.
- **P39: footsteps sound too harsh.** Walking on the village tiles and cobbles sounds like thudding on the floor rather than a natural walk. Review footsteps on every surface: softer, varied, quieter, and matched to the walk cadence.
- **P40: gathering health bar should feel smoother.** The owner sent a reference GIF (ref_26, kept outside the repo; reference only, not to copy). He wants a smooth, functional bar for everything that takes damage while gathering (trees, rocks, ore), and no bar for foraging pick-ups. The team designs its own version: Skill-feel builds 2–3 variants and the AD picks.
- **P41: UI overlap and polish.** Nothing may overlap anywhere. The bottom-right "press Tab" menu hint overlaps the hotbar. Style must look professional, not "too smoothly rounded / AI-looking": tighter radii, crisper edges, consistent grid and spacing.
- **P42: character screen hub (SPEC v18).** One central character screen shows all skill levels (not only via K), equipped tools and accessories, the backpack, and the current outfit. Outfits are created only at the wardrobe; saved outfits can then be switched freely from the character screen.
- **P43: higher-tier trees are all clumped in one area.** Spread them across the world, rarer (SPEC v20).
- **P44: uneven, bumpy terrain.** For example, the soil path leading out of the village. The terrain should be smooth except at cliffs and rocks, and ready for mounts later (SPEC v20).
- **P45 (SPEC v21):** gathering uses left-click with the equipped tool and no "Press E" prompts. Hits must physically connect, so misses are possible. Hunting near-miss leniency. Loot rolls are individual, and party loot is duplicated.
- **P46: NPC speech bubbles clip into ceilings indoors.** The bubble goes half through the ceiling and can't be read. Bubbles must always be readable: draw them on top (no depth test) and clamp them to the screen, or keep them under the ceiling indoors.
- **P47: a coat rack blocked the tavern doorway.** It seems fixed now, but add a test so no prop ever obstructs a doorway.
- **P48: building geometry.** Wall pieces clip through doors on villagers' houses, and one building has a fully open barn door with a solid wall behind it. Doors must open onto real openings, with no wall through the door frame.

## P49 (owner, v0.2.2 character creator, 23 Dec 12:08) "clear problems with texture clipping"
Screenshot: team/review/owner_P49_creator_clipping.png (masculine body, white shirt + black waistcoat/cape, Bushy Beard).
Producer read:
- The black waistcoat/vest layer shows THROUGH the white shirt in jagged patches across the chest (layer fighting / shirt poking through the vest, or the vest's shrink-wrap failing on the masculine chest).
- The Bushy Beard floats as a brown blob under the chin, not fitted to the new masculine face kit. It also makes more sense in the creator's "Facial hair" section than under Accessory.
- The cape/back panel sits as a flat black sheet with hard edges beside the arms.
- The shirt sleeves bunch at the shoulders, and the hands are splayed like claws in the creator idle.
Owner: Wardrobe (layering + beard refit), Body (masculine chest/shoulder fit), Face (beard to Facial hair).
Acceptance: every top × outer layer combination on all 6 bodies is checked in a Forward+ creator-view sweep with no inner layer visible through an outer one. Add an automated "layer poke-through" test (sample the outer garment's depth vs the inner garment's) so this cannot ship again.

## P50 (owner, v0.2.2, 23 Dec 12:12) Rowan Birchwell's carpenter house: the open barn-door workshop bay with the tool board
- With the player inside the open workshop bay and the camera looking OUT, a load of world props unload or vanish.
- With the camera looking IN, the player character starts to disappear.
- Probable causes to check:
  (a) WorldPerf or interior culling treats the new P48 workshop bay as an "inside" volume and hides the exterior, or the bay is missing from the door/entrance list, so the interior logic flips.
  (b) occlusion culling occluders baked from the old solid back wall (the wall was removed in P48);
  (c) the camera collision/fade, or the "hide player when the camera is too close" rule, firing on the bay's walls and beams;
  (d) the merged-mesh perf cache (perf_bake) still holding the pre-P48 building.
- Owner asks whether it happens elsewhere. Sweep every building with an open doorway, archway or bay.
Owners: Performance (WorldPerf, occluders, cache), Lookdev (the P48 bay geometry), Skill-feel/Player camera (the fade rule).
Acceptance: a new test walks into every open bay or archway, turns the camera 360° and asserts that no exterior prop within 40 m stops drawing and the player is never hidden while the camera is more than 0.6 m from the player.

## P51 (owner, v0.2.2, 23 Dec 12:13) Seats in the player house
- While sitting on the house chair you can still move with WASD and float around in the sitting pose. Movement input must be locked while seated; any movement key stands you up cleanly first.
- You sit hovering off the edge of the chair instead of in the middle. EVERY seat (chairs, stools, benches, sofas, tavern and dice stools) must snap you to its seat anchor: centred on the seat, facing forward, hips on the cushion height. Likely cause: the v24 starter props became Farm buildings, and the seat points no longer line up with the moved or rotated mesh.
## P52 (owner) Bed
- Lying down on the bed is diagonal. You must lie centred along the bed's long axis, with your head on the pillow, for every bed and in any rotation.
## P53 (owner) Lamp + general texturing
- The house's corner floor lamp has no top (an open shade seen from above) and the bulb looks like it's floating. Close the shade, add a cap and a bulb socket, and add a fitting.
- Owner: "we need to work on texturing as well". Schedule a furniture and props art-quality pass: closed meshes, nothing floating, proper materials, and check every piece from above and below.
Acceptance P51/P52: a test sits on every seat type and lies on every bed in 4 rotations, asserting hips within 5 cm of the anchor, facing within 5°, no movement while seated or lying, and a clean stand-up.

## P54 (owner, v0.2.2, 23 Dec 12:16) NPC Maple Honeycrust floats while walking around the village
- Villagers must stay grounded on terrain, paths, steps and the plaza at all times. Likely cause: navmesh or snap height after the v31 800 m resize, the v20/P44 terrain smoothing, or nav only being baked ±130 m. Add an NPC-grounding test: every villager on their full daily route, asserting feet within 5 cm of the ground.
## P55 (owner) Main quest can be soft-blocked by planting early
- During the soil and planting quest you can plant seeds whenever you want before the quest asks, which can block the main-line progress. Main-quest steps must not be skippable into a dead end. Either gate the seeds and the action until the step is reached, or make the step accept or credit already-done work, so planting early never blocks. Audit EVERY main-line step for the same pre-emptive soft-lock.
## P56 (owner) Tilled soil furrow lines point in different directions
- The owner finds the mixed furrow directions bothersome. Make all furrows run the same way: aligned to the plot grid, or to one world axis per plot, consistently. Alternatively, remove the lines. Preference: aligned.
## P57 (owner) Build-mode Move: hard to tell what you're moving
- In the build menu's move-objects mode it's hard to see which object is selected. The owner wants Move on CTRL: hold or press CTRL to show a centre-screen reticle, and point it directly at the object to move. Highlight the targeted object (outline + name tooltip) before picking it up, and show a clear placement ghost while moving. Keep Z for grid/free and R for rotate. Update the key hints and the controls panel.

## P58 (owner, v0.2.2, 23 Dec 12:17) Rowan Birchwell (carpenter) hammers thin air
- His work loop swings a hammer at nothing. Every villager job animation must have its prop target in place: a workbench, plank or anvil at the hammer's contact point, aligned to the work spot after the 800 m resize and the P48 workshop changes. Audit all job loops (smith, baker, carpenter, fisher, gardener and so on): the tool contact meets a real surface, and the villager stands at the station facing it.

## P59 (owner screenshot, v0.2.2, 23 Dec 12:18) Village dog by the Help Board
Screenshot: team/review/owner_P59_village_dog.png
- The dog is giant (taller than the player), standing on top of the planter or rocks behind the Help Board, so it floats above the ground.
- Its style is a toy or chibi plush with a horn-like tuft, round eyes and smooth vinyl. That breaks the owner's "never chibi" rule and doesn't match the Disney-style characters.
- Fix: real-dog proportions at correct scale (a corgi or shiba is about 0.35–0.45 m at the shoulder), grounded on walkable ground with nav, and restyled in the same family as the characters (fur shading, believable anatomy, expressive but not toy-like). Feeds the planned pets work (backlog: cat, dog, butterfly).
- The same screenshot shows the P49 waistcoat poke-through on the player's chest again.

## P60 (owner, 23 Dec 12:18) Carrying Biscuit (lost-pet event, src/events/ev_lost_pet.gd + src/npc/npc_pet.gd)
- Picking Biscuit up to return him to Pip parks the dog floating on the player's head. Carry him cradled in the arms at chest height: attach to both hand bones (or a chest socket), use a carry pose layered on the upper body while walking and running, and let the dog play a content idle (tail wag, head look). Put him down gently on return.
- The owner didn't realise it was an event. That's fine by v16 (events not announced), but picking him up should show a small toast or speech bubble naming who he belongs to ("Biscuit belongs to Pip!").

## P61 (owner screenshot, 23 Dec 12:19) Returning Biscuit to Pip Clover. Screenshot: team/review/owner_P61_pip_clover.png
- P60 confirmed: Biscuit is giant and floats above the player's head.
- Pip Clover (child NPC) sits in mid-air: a sit pose with no seat under her. The elder villager in blue (bottom) also looks crouched or sitting on nothing. NPCs may only play a sit pose at a real seat anchor (bench, stool, ledge, ground-sit clip on the ground); otherwise stand.
- Pip's name label ("Pip Clover / Young Explorer") renders half-hidden behind the signpost. Labels should draw on top (no depth occlusion by props) or offset clear, the same as the speech-bubble always-readable rule.
- There's a second, smaller dog beside Pip, also in the plush/toy style (see P59 restyle).
- The signpost appears to intersect the flower planter.

## P62 (owner, 23 Dec 12:19) Pip's dog already at home during the lost-dog event
- While the "return Biscuit to Pip" event is running, Pip's dog (npc_pet) is also walking around beside Pip, so there are two Biscuits. While the event is active, the resident pet must be hidden or despawned, so only the lost Biscuit exists. On return, the carried Biscuit becomes the resident pet again: one continuous dog, with no duplicate.
- Audit every event that "borrows" a resident NPC or pet for the same duplication.

## P63–P70 (owner, v0.2.2, 23 Dec 12:28)
- P63 Stutter entering some interiors: they take a while to load. Probably first-entry indoor GI/probe bake (v26), interior furniture streaming, or shader compiles. Prewarm during the loading screen or spread over frames; no visible hitch on any door.
- P64 SCALE: flying bugs look massive, mining nodes and rocks look way too big. Do a full scale pass against the player (about 1.7 m): bugs at real-insect scale with readable VFX instead of size; rock and ore nodes knee-to-hip height at most; trees fine.
- P65 Rock placement looks out of place, even on the old map. Covered by SPEC v33 natural placement; apply the "where rock belongs" rules to the current map as well.
- P66 Fishing aim: while holding LMB to aim a cast, the player must still be able to WALK (strafe or reposition) to line up the cast.
- P67 Fishing pools:
  (a) Pools don't disappear once fished. Make depletion PER PLAYER: once you've fished a pool it vanishes for you; others who haven't fished it still see it.
  (b) Pools respawn like nodes (timer, elsewhere), so players roam between pools.
  (c) Pools are WAY too big, covering most of the lake. Make them small rings, about 1.5–2.5 m radius.
- P68 Gathering health bar: fine, but needs more polish.
- P69 ANIMATION: "the animations need a hell of a lot more polish". Emotes (clap, sit, think and others) look really weird and need a massive overhaul, both the animation and the icons.
- P70 STICKERS: overall quality is poor and needs a massive overhaul. The "come here" pointing finger looks weird: remove it or rethink it.
Owner: "Everything kind of needs more polish." Polish is the priority theme going forward.

## P71 (owner, 23 Dec 12:30) Player-house lighting at night
- Inside your own house at night it's far too bright. The corner lamp and every placeable light decor blast a big area.
- Make every placeable light a cozy, warm ambient light: small range (about 3–5 m), soft falloff, modest energy, warm colour, optional soft shadow on High+. Several lamps should build a cozy room, never floodlight it.
- Every light decor can be toggled on/off with interact (E), with a soft click sound and a fade of about 0.3 s. The state is saved per light and synced to visitors. Optional later: a dimmer and colour temperature.
- Check v26 indoor exposure (+12%) and the indoor GI with lamps off: a room at night with all lamps off should be dim and moody but navigable (moonlight through the windows).

## P72 (owner, 23 Dec 12:33) Stutter while walking + distant grass missing / world "loading with you"
- In the distance the ground looks perfectly smooth, as if no grass is loaded. As you walk, grass and details appear around you, so the world visibly streams in. That looks wrong. Fix: grass LOD with distance impostors or a far-field texture so the far ground reads as grassy (colour and normal variation, low-cost far blades or a shell-textured terrain), and hide the fade ring by fading blade density/height over a wide band instead of a hard visibility range. Apply the same to small props (no visible pop ring).
- Producer analysis of perf_20261223_120545 (v0.2.2, ~26 min, High, 1600x900):
  - In-world fps: forest 56, village 53, plaza 50, valley 58, home 70, tavern 55, tailor 44.
  - 667 hitch rows; 640 are CPU (process) dominated, only 27 physics. By last_action: panel 271 (!), gain 83, leave 73, use 71, travel 62, enter 18, build 5.
  - "panel" hitches (opening or closing any UI panel or menu) cost ~150 ms, the biggest single source: probably panels being built or instanced on open, the character preview viewport, or font/shader first use. Panels must be pre-built or cached, with no allocation on open.
  - "gain" (item pickup feed / XP popups) and "use"/"leave" also hitch: check the toast, feed and popup instancing.
  - Interior "enter" spikes up to several seconds of process time (tavern), confirming P63.

## P73–P82 (owner, v0.2.2, 23 Dec 12:36). "We need to do a full polish check of pretty much everything."
- P73 Forage (wild berries, fibergrass, wildflowers): picking one up just shrinks it. Each forageable should be its own node that disappears on pickup (a little pop/pluck VFX) and respawns later, like trees and rocks.
- P74 Wildflowers have their own grass patch (a grass-card base) on top of the world grass, so it's grass on grass. Remove the baked grass base from forage models and sit them in the world grass.
- P75 Village waterfall: doesn't look like it's flowing. Make it as convincing as the open water: scrolling layered flow, foam at the top lip and the base, spray/mist, ripples in the plunge pool, wet rocks. Remove the floating rocks on the waterfall.
- P76 Water surface: flickering shimmers of light when moving the camera (specular aliasing or sparkle noise on the water shader, TAA flicker). Stabilise: specular AA, clamped sparkle, temporal-stable normals.
- P77 Water/stream audio is incredibly loud and harsh. Lower it a lot, soften the high end, use proper distance attenuation, and blend between calm stream and river.
- P78 Fisherman's shack on the river:
  - No proper way up to it or onto the pier: the player can't get onto the pier, and NPCs walk down the side of the pier into the water and float.
  - Add a real path, steps or ramp to the pier and shack, and fix the NPC nav (no water walking).
  - Clipping textures on the shack wall.
  - Possibly enlarge the shack.
- P79 Under the pier, turning the camera makes nearly the whole world unload until you turn back. Same family as P50: culling or occlusion is wrong under or inside structures. "Lots of camera checks, basically anywhere someone's walking."
- P80 A tree's top (crown) floats, not attached to the trunk. Audit every tree variant and every placed tree on the terrain for crown/trunk detachment, especially after the 800 m stretch and terrain smoothing.
- P81 General: "if it's just a first round, completely fine", but polish is now the top priority across the board.
- P82 Climbing isn't in yet. Expected: climbing and gliding are scheduled with mounts after the animation polish (SPEC v32). Told the owner.

## P83 (owner, 23 Dec 12:37) Running through the village archway teleports you home
- You have to run around the arch to enter the village. See SPEC v34: no walk-through trigger, a separate Home Gate beside the road with "E Go home", plus "Go home" on the map and pause menu.

## P84 (owner, 23 Dec 12:41) Village square: congested, props colliding. Owner wants the next build's first map to be COMPLETE and polished
- The fountain square still feels too congested.
- The notice board pokes through flower beds and sits right in front of the baker's area.
- The Help Board pokes through a tree that has benches around it.
- Two benches face the fountain one behind the other (stacked in a row), which looks odd.
- The well is "plopped" there and pokes through a bush.
- A small forge or hearth-flame brazier with ember particles next to the Hearthlight Ledger: unclear what it is. You can jump from a nearby bench INTO the flame. It needs a clear purpose or label, proper collision, and no bench next to it to jump from.
- Owner: "I want a completely, fully polished first map that looks great, feels lively, characters aren't floating around. Don't make any errors with it this time around. I want to feel like this is now the completed first map on the next time that I load the game."

## P85 (owner, 23 Dec 20:45) Peace emote fingers face the wrong way: reads as an offensive V sign (UK)
- The palm must face forwards (away from her face), visible to people in front. Verify from front, 3/4 and the gameplay camera, and do the same for the sticker/icon. Add a test assertion on the palm direction at the hold.

## P86 (owner, 23 Dec 20:46) Heart Hands doesn't form a heart
- Owner reference: the classic two-hand heart. Both hands curve, the fingers of each hand bend together, and the fingertips/knuckles meet at the top centre to form the two rounded lobes. The thumbs point down and touch at the bottom to form the point. There's an open heart-shaped gap in the middle. Pose reference images are outside git at /home/claude/refs/ref_heart_hands_*.png (owner refs, never in git or builds).
- Applies to Heart, Heart_m (an above-head version is fine if it's the same hand shape) and the heart sticker/icon.
