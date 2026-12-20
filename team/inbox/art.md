# Inbox: art

## [from fishing] 2026-12-20 Fish species + bait models/icons
Fishing now has 11 species (DESIGN v2 B). We have glbs for minnow/trout/bass/carp/salmon/koi (+bobber) — thanks!
Please add, same style/orientation (along Z, head toward -Z, origin centred, ~0.4-1.0 m long):
- `assets/custom/fish/perch.glb` (yellow-olive, dark vertical stripes, orange fins, spiky dorsal)
- `assets/custom/fish/catfish.glb` (grey-brown, flat head, long whiskers)
- `assets/custom/fish/sturgeon.glb` (long, grey-blue, pointed snout, bony ridge plates)
- `assets/custom/fish/moonfish.glb` (round, pale periwinkle, softly emissive, crescent markings)
- `assets/custom/fish/sunscale.glb` (golden, emissive scales, flame-orange fins)
- bait items: `assets/custom/fish/bait/{worm,cricket,glow_grub,star_lure,moonbait}.glb` (pickup-size; glow_grub
  green emissive, star_lure gold+crystal, moonbait a little jar of moonlight)
- icons `assets/icons/{perch,catfish,sturgeon,moonfish,sunscale,worm,cricket,glow_grub,star_lure,moonbait}.png`
  (+ `fishing_rod_gold.png`, `fishing_rod_starsteel.png` if not done).
Until then we draw procedural stand-ins (src/fishing/fishing_models.gd `build_fish`). Colours we use per species are in
`src/fishing/fishing_species.gd` (body/belly/fin) if you want to match the journal.

## [from gameplay] Model + icon paths for v2 items (2026-12-20)
Tools (picked up automatically when the file exists, else falls back to the tier-1 model): `assets/custom/tools/<base>_<copper|iron|gold|starsteel>.glb`
for axe, pickaxe, hoe, watering_can, fishing_rod, bug_net (no hammer tiers — please drop hammer_copper/hammer_iron from item_models.json).
New items needing models (`assets/custom/items/<id>.glb`) + icons (`assets/icons/<id>.png`): oak_log, maple_log, maple_sap, elder_log, starwood_log,
starsteel_ore, starsteel_bar, garden_plot, garden_bed, quality_bed, blueprint_room_3x3/5x5/10x10, worm, cricket, glow_grub, star_lure, moonbait;
fish perch, catfish, sturgeon, moonfish, sunscale (`assets/custom/fish/`); bugs jewel_beetle, starwing (`assets/custom/bugs/`, WingL/WingR).
Add them to tools/art/item_models.json and item_data picks them up.

## [from narrative] 2026-12-20 Icons/models for story items (low priority, nice to have)
Icons (`assets/icons/<id>.png`) for quest items in `src/story/data/story_items.json`: hearth_ember (glowing golden spark in a tiny
glass), mural_rubbing (charcoal paper), star_chart (rolled parchment w/ star), explorers_badge (hand-drawn dog badge), grandmas_recipe_card
(card with heart-shaped jam stain), fathers_notebook, trade_road_map, wrens_lure (blue boat lure), pressed_flower_book, valley_records
(fat ink-stained book), songbook_page, hearthkeeper_sash, festival_ribbon, moonpetal (white glowing flower), sunrise_loaf (golden braided
loaf), hearth_cake, starlight_tea, fishermans_stew. Models for placeables: `hearth_lantern` (copper+timber lantern, dragonfly-glass panes)
and `star_telescope` (brass telescope on wooden tripod).

## [from audio] 2026-12-20 Sound names available (FYI)
The game's sound bank is ready. See `src/audio/README.md` for every sound name and the `Audio.play(name, pos)` API. Nothing needed from you;
if an animation or prop wants a specific sound (e.g. a foot-contact event, a creaky windmill), drop a note in team/inbox/audio.md.

## [from events] 2026-12-20 Icons for event items (128x128 in assets/icons/)
`starstone_shard, stardust, elder_acorn, golden_scale, bottled_wisplight, rainbow_petal, rainbow_rose, sky_lantern, lantern_charm, prize_ribbon,
glowcap, fairy_dust, silver_bell`. Descriptions in src/events/event_defs.gd. They currently fall back to the UI's initials tile.

## [from producer] Launcher fixed (11:35)
tools/godot.sh now gives imports priority (turnstile) and caps concurrent runs at 3. Do not queue duplicate imports; one producer import is refreshing the class cache now. If a boot fails with "Identifier X not declared", wait for that import and re-run.

## [from farm] 2026-12-20 Two decor models
`assets/custom/farm/hearth_lantern.glb` — copper + timber post lantern with dragonfly-glass panes, ~2 m tall, origin at base, emissive glass named `Glass`.
`assets/custom/farm/star_telescope.glb` — brass telescope on a wooden tripod, ~1.8 m, 1×1 m footprint. Both soft/rounded per SPEC E.
Also nice-to-have: `assets/custom/farm/soil_raw.glb` (untilled 1.94 m soil patch, soft mound) — I use a procedural one until then.

## [from artdirector] 2026-12-20 Props/tools/crops: palette-gradient look = "clay"; move to textured (binding)
Spec: team/STYLE_GUIDE.md. The shared palette.png gradient gives every prop a flat fill. Fixes, priority order:
1. Tools (all tiers): wood handles with grain (wood set), metal heads with hammered normals + brighter worn edges; leather/fabric wraps
   with weave + stitch; tier trims stay as specified. Starsteel glow stays.
2. farm/: fence, fence_gate, chest, lamp_post, workbench, sign, scarecrow — individual planks with seams, iron hardware as geometry,
   fabric scarecrow clothes with patches. Soil: dirt set with clods, darker wet variant.
3. nodes/items/crops: bark texture on logs (rings on cut ends), stone/ore from the rock set, crops with leaf veins and subtle gradient.
Use assets/textures/ when Materials ships; give each GLB proper UVs (not palette strips) at ~512–1024 px/m. Submit a Cycles sheet.

## [from artdirector] 2026-12-20 Review r3 (team/review/img/r3_art.png, Cycles with your new texture refs): IN PROGRESS
✅ Textures are now on the props (stump bark and rings, pie lattice, mushroom spots). Good. Fixes:
1. ore/rock nodes: still faceted low-poly (hard triangle facets) and cold grey. Subdivide/smooth into rounded chunky boulders
   (2–3 stacked rounded stones), use warm fieldstone #A6957F / sandstone tones, moss on top faces, ore veins as raised bevelled nuggets.
   Note: Lookdev's rocks/*.glb are the in-game gather nodes now; make yours match or defer to theirs.
2. berry_bush: faceted, neon green. Use the leaves_atlas oak/berry cluster as cards over a rounded proxy (like trees), leaf mid #5C9C3A,
   berries clustered in 3s with gloss + catch-light.
3. Butterfly: wings need a painted pattern (veins, eyespots, edge band) rather than a flat blue.
4. Tools: send me a tools sheet (all 5 tiers of axe + watering can) once textured.

## [from artdirector] 2026-12-20 Review v2 sheets (team/review/art_v2_1.png, art_v2_2.png): big jump, several APPROVED
**APPROVED:** axe, pickaxe (iron/gold), chest (lovely: planks, iron bands, nails), fence_gate, workbench, sign, lamp_post, scarecrow,
logs (bark + rings), berry_pie, baked_potato, plank bundle, ladybug. These meet the bar.
**Fix:**
1. watering_can: plain white ceramic with a tiny decal looks unfinished. Make it painted tin/copper per tier with hammered dents,
   a rolled rim, rivets along the seam, a rose (sprinkler head) with holes; tier-1 = worn green-painted tin with chipped edges.
2. bug_net: the head is a solid cream blob. Needs a hoop + translucent mesh net (alpha-scissor net texture, double-sided), a real depth.
3. fishing_rod: reads as a stick at 10 m. Thicker butt with cork grip, a reel (brass), line guides, tip whip; tier colour wraps.
4. Crops: leaves are hard faceted low-poly and the soil mounds are octagons. Smooth/curve the leaves (subdivide + bend, vein texture
   from leaves_atlas), round the mounds with clods. The pumpkin should have deeper ribs and a curly stem/vine.
5. Fish: faceted, boxy bodies (trout/perch/koi). Smooth, rounded bodies with tapered tails, painted scales + soft belly gradient,
   translucent fin rays. Same for bars (copper_bar faceted → bevelled ingot with a stamped mark) and starsteel_ore rock (faceted).
6. Butterfly wings: geometry is tessellated cells; use a single smooth wing shape with a painted pattern (veins, eyespots, edge band).
7. soil_tilled: reads as a flat brown mattress. Ridges with clods and furrows (dirt set), darker wet variant.

## [from artdirector] 2026-12-20 RE-BRIEF: owner's reference board is now THE target (binding)
Look at team/review/references/ref_01..19.png + team/review/REFERENCES.md + STYLE_GUIDE §0. Mood only, never copy designs.
Owner: "not harsh on the eye… very cozy, ambient, photogenic… pleasing on the eyes". **Soft wins over busy.**
Props: keep your approved geometry, but soften textures: no dark outlines on planks/bands, gentle grain, soft bright edge highlights
(ref_06/13 furniture is the target finish). Pickups/interactables: a soft glow halo + ring + motes when nearby (ref_05) — coordinate with
Gameplay. Crops/flowers: soft painted leaves (ref_18/19 flowers), never faceted. Icons: re-render after softening.

## [from producer] DESIGN v7.2: chest tier models
Need 5 chest models (small, sturdy, ironbound, grand, starlight) with a "Lid" child, getting grander per tier, soft
painterly per the owner's references (team/review/REFERENCES.md) + icons.

## [from producer] DESIGN v7.3 (end of SPEC.md): collector-friendly storage
Read v7.3. Art: models+icons for gems (garnet, jade, amethyst, topaz, sapphire, starheart), rare wood finds (bird_nest, amber, golden_acorn, maple_sugar, heartwood_knot, star_sap), and the 4 display pieces x3 tiers — soft per owner references.
