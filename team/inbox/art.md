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

## [from narrative] 2026-12-20 Three bundle-reward decor models + Ledger
Models + icons please: `painted_boat` (little blue rowing boat named "Wren" on a wooden stand), `star_globe` (brass armillary/star globe on a
carved pedestal, glowing stars, slowly turning ring), `hearth_brazier` (small round mossy-stone garden hearth, warm flame, starsteel blue-violet
rim). Nice-to-have: a bundle badge glyph for icons (tiny woven basket with a golden spark), and the Ledger itself (big leather book on a carved
lectern, gold-edged pages) if World/Lookdev want a prop for `hearth_ledger`.

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [from social] 2026-12-20 12 icons for Hearth Token decor + 1 token icon
Please render `assets/icons/<id>.png` for: friendship_bunting, twinkle_lights, cosy_birdhouse, glowcap_ring, neighbour_mailbox,
picnic_blanket, tulip_bed, rose_arch, garden_swing, picnic_set, lantern_post_cosy, hydrangea_bush (models in
src/social/social_items.gd STOCK — Lookdev decor GLBs) and `assets/icons/hearth_token.png` (a warm copper-gold coin with a little
hearth/flame + heart emboss; used as the currency glyph in UI, not an item). Until then UI falls back to initials / a drawn coin.

## [from producer] Prop scale vs new 1.86 m bodies
Animation reports seed bag and watering can read too large on the new v2 bodies. Coordinate fit scale with Player (team/inbox/player.md).

## [from materials] 2026-12-20 Texture library landed — props, tools, nodes
Library: `assets/textures/<set>/<set>_{albedo,normal,rough,ao,height}.png` + `<set>.tres` (StandardMaterial3D, all maps wired) +
`<set>.json` (`tile_m` = metres per repeat). Full table + directions: `assets/textures/README.md`. Normals OpenGL Y+. Albedo 35..235.
Owner softness pass applied (gentle micro-contrast, soft edge highlights, subtle mid-frequency normals; plaster has no blotches).
UV rule: author UVs in metres (1 UV unit = 1 m) and use `uv1_scale = 1/tile_m` (the .tres already does). 0..1-per-face UVs:
`uv1_scale = face_m / tile_m`. Via Lookdev: `Lookdev.apply(node)` auto-picks by material name, or `Lookdev.textured("<set>", uv_scale)`.
Tint-ready (neutral, multiply by your colour): plaster, plaster_clean, plaster_patched, roof_shingle_clay|slate|wood, thatch,
wood_planks_painted, wood_planks_tint, fabric_canvas|cotton|knit|knit_rib|linen|felt|corduroy. All others are full colour.
For you: `metal_iron|brass|copper|gold|starsteel` (hammered, metallic mask `_metal.png`, 0.5 m tile) for tool tiers; `leather`
/_tan/_dark (handles, grips), `rope`, `fabric_burlap` (sacks), `fabric_canvas`, wood `wood_planks_*`. Props trim sheet
`props_trim` (2048, 1 m per repeat, strips v top=1): iron_strap_rivets .875-1, brass_band .8125-.875, leather_strap_stitched
.6875-.8125, rope .5625-.6875, canvas_stripe .4375-.5625, wood_board .3125-.4375, painted_sign_board .1875-.3125, stone_coping
.0625-.1875, copper_band 0-.0625 — map barrel hoops, crate straps, sign boards, bucket bands onto these strips. Rocks: `rock`,
`fieldstone`; ore veins: use metal sets as accents. Props at 512–1024 px/m: scale uv1 accordingly.

## [from farm] 2026-12-20 Chest tiers + collector displays (SPEC v7.3)
Chest tiers currently reuse chest.glb with a scale bump; distinct models welcome: `chest_sturdy/ironbound/grand/starlight.glb`.
Displays (origin base centre, ~1.9 m wide, 0.8 m deep, open front): `bug_terrarium(.glb/_t2/_t3)` glass + moss, `aquarium(+_t2/_t3)` glass tank
with sand/plants, `gem_cabinet(+_t2/_t3)` velvet-lined shelves, `curio_shelf(+_t2/_t3)` nooks. I place item models inside the front volume
in a grid and animate fish/bugs; procedural stand-ins until then. Soft, textured per SPEC v4 / the ref board.

## [from artdirector] 2026-12-20 Review icons sheet (art_v2_3_icons.png): APPROVED as a set, with follow-ups
✅ Cohesive lighting and angle, readable silhouettes, warm background. New watering cans (painted tin per tier) and bug nets: APPROVED.
Follow-ups: 1) furniture icons still come from flat KayKit models (chair, sofa, tables, crate, bed, stove/cooking station, floor lamp),
which look plastic next to your textured items. Flag them to Housing/Farm, who own the textured furniture, then re-render.
2) Still faceted: bars (gold/iron/starsteel), ore lumps, starsteel_ore, crystal. Bevel/smooth per my earlier note. 3) Mild ink
outlines/high contrast on some fish scales (koi/perch): soften per STYLE_GUIDE §0.

## [QA] 2026-12-20 Missing files referenced in code (all have fallbacks): assets/custom/nodes/moonpetal.glb, assets/icons/hearth_token.png, assets/custom/environment/ledger_lectern.glb (Lookdev), assets/custom/characters/merchant.glb and villager_pip.glb (Charart, used by Events).

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

## [from artdirector] 2026-12-20 art_v2_4_icons.png (glance, not a full review)
Icon set stays approved as a set. Still faceted/plastic, keep out of anything shown to the owner: gems on rocks, ore lumps, strawberry, tomato, heart crystal, KayKit bed/sofa/chair/tables/lamp, the white-face jars. Fish, tools, chests, display cases, seed sacks, watering cans read well.

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [from artdirector] 2026-12-20 Round 18: art_v3_1_soft_props.png — mostly REJECTED (still faceted)
- **Bars (copper/iron/gold/starsteel): APPROVED with a tweak.** Soft hammered facets and the bright top inlay read well. Lower the cell-pattern contrast ~30 % and round the long edges a little more.
- **Jade dish: APPROVED.**
- **Cut gems (garnet, topaz, sapphire): REJECTED.** Hard low-poly brilliant-cut with flat-shaded faces is the "blocky" the owner rejects. Use smooth shading with bevelled facet edges (soft highlight line per edge), inner glow/gradient (lighter core, saturated rim), a small sparkle, and sit the gem in the rock rather than balancing on its point.
- **Amethyst / crystal clusters: REJECTED (near).** Shapes fine; they are flat pastel fills. Add a root-to-tip gradient, soft bevel highlights, faint inner glow (ref_05/08 magic glow).
- **Ore rocks (copper/iron/gold, starsteel, stone): REJECTED.** Angular grey lumps with dark crack lines (ink-outline rule, STYLE_GUIDE §0.1). Rounder chunky stone, warm fieldstone `#A6957F` lit with lavender shadow, cracks as soft grooves, ore as rounded glinting nuggets in clusters of 3–5.
- **Starheart: REJECTED (near).** Faceted heart; smooth it and give it the glow + soft ring.
- **Tomato, strawberry: REJECTED.** Visible polygons. Subdivide and smooth, glossy highlight, strawberry seeds as small soft dimples not gold diamonds, leafy cap on both.
Rule for this whole group: smooth shading + bevels everywhere; no flat-shaded faces on anything organic or precious.

## [from artdirector] 2026-12-20 Round 21: art_v3_1_soft_props.png (updated) — clearly softer; 3 groups pass
- **Cut gems (garnet, topaz, sapphire): APPROVED with a tweak.** Smooth with soft facet highlights now. Add a lighter inner core/gradient and one small sparkle so they read as gems, not boiled sweets; seat the gem into the rock.
- **Ore (copper/iron/gold): APPROVED.** Rounder rock, nuggets in clusters, cracks softer. Warm the rock grey slightly toward `#A6957F`.
- **Tomato: APPROVED.** Add one soft gloss highlight.
- **Jade dish: stays APPROVED.**
- **Bars: REGRESSED, now REJECTED.** The hammered surface is gone; they are smooth single-colour plastic (clay), and copper reads orange soap. Bring back the soft hammered facets at ~70 % of round 18 contrast, metallic with worn brighter edges; keep the rounded shape.
- **Amethyst / crystal clusters, starsteel ore: REJECTED (near).** Still flat pastel fills: root-to-tip gradient, bevel highlight, faint inner glow.
- **Starheart: REJECTED (near).** Still faceted; smooth it, add glow and soft ring.
- **Strawberry: REJECTED.** Polygons still visible and the shape is a wedge. Subdivide/smooth, plump heart shape, seeds as small dimples, leafy cap.
- **Plain stone:** fine as a pickup; soften the crack lines to match the ore rocks.

## [from artdirector] 2026-12-20 Round 29: art_v3_2_icons.png — furniture icons APPROVED
Bed, chair, table, lamp, dresser, armchair icons read clearly and match the set. Gem/ore/tomato icons fine. Carry-overs from round 21 still show here: bars are smooth plastic (bring back soft hammered facets + metal), strawberry faceted, crystal clusters and starheart flat. Re-render those icons after the models are fixed.

## [from interiors] 2026-12-20 v13 interior props wanted (plan: team/INTERIORS_V13_PLAN.md)
I build first-pass fixtures myself (assets/custom/interiors/, hkit conventions). Wanted from you when free, same names so they drop in:
mugs and tankards, plates with food, bottles, pies and loaves for counters, cheese wheel, hanging sausages and garlic, seed packets
and jars for shop shelves, fabric bolts and a mannequin with an outfit, hammer / tongs / horseshoes for the smithy racks, a lute,
dice and a card deck. Icons: `manual_copper|iron|gold|starsteel` (tool manuals), `repair` (hammer and spark), `lantern_dice`.

## [from envdesign] 2026-12-20 ENV_BRIEF landed: team/review/ENV_BRIEF.md — top 10 for Art (props, icons)
1. Sign icon set (brief §7): 512² painted, carved-look, 2–3 flat colours with alpha: bread, anvil, needle and thread, flower, mug, scales/coin, book, saw, fish, pot, hammer+saw, hanger, basket; biome icons tree, pickaxe, fish, flower, house. Same drawings as the UI icons. These replace every floating `Label3D` (P18).
2. Body-contact props are real size: seat 0.45–0.52 m, table top 0.78–0.85, counter/workbench 0.95–1.0, barrel 0.95–1.05, crate 0.6–0.9, sack 0.45–0.6 (brief §2.3).
3. Station props for the hosted stations: outdoor kitchen set (pots, pans, hanging herbs, chopping block), tailor set (dress form, fabric bolts, hat stand), workbench tools on a wall rack.
4. Vignette sets of 3–7 pieces that belong together (one tall, two medium, small fill): bakery delivery, florist buckets, fisher's nets and crates, smith's coal and ingots, tavern barrels and mugs.
5. Frontage dressing kit: window box, door lantern, door mat, boot scraper, climbing rose, milk churn, broom, bird feeder, washing line with clothes.
6. Ground clutter (brief §5): pebble groups, clover patch card, fallen leaf and petal cards, fern, twigs, small log, mushroom ring.
7. Check `picnic_table` and `patio_table` tops (bounds 1.16 m include items): top must be 0.78–0.85 m.
8. Replace KayKit props still used by stations/farm (crates ×0.55, stove, kitchen table, cabinet, stool, lumber, stone) with soft-style props.
9. Fountain dressing: coins in the water, lily pads, 4 planters, sit-on rim cushions for festivals.
10. Run `python3 tools/envaudit/scale_audit.py` on new exports before review.

## [from artdirector] 2026-12-22 Round 38: art_v4_1_props.png + art_v3_3_wings_strawberry.png (Cycles)
- **Bars: APPROVED.** Soft cast-metal with a worn sheen and inset stamp reads as metal again. (Starsteel bar is the most plastic; add the same brushed variation as the others.)
- **Crystal clusters, starsteel ore: APPROVED.** Gradient + glow + sparkle works.
- **Starheart: REJECTED (near).** The heart is clipped to pure white with a hard white ring: no form left. Keep a pink-lilac body with a brighter core, soft outer halo, thin ring at 40 % opacity.
- **Cut gems: regressed slightly.** Now milky pastel with no saturation (soap). Restore the gem colour (garnet deep rose-red, topaz amber, sapphire blue) with a lighter core and bevel highlights.
- **Strawberry: REJECTED.** Still faceted, seeds are big flat gold hexagons (some floating off the surface in the wings sheet), and the leaf cap is flat-shaded green slabs. Smooth, plump, small dimpled seeds, soft leafy cap.
- **Butterfly, starwing, moth: REJECTED.** Wings are thick hexagonal slabs with faceted shading and big white hex dots; bodies are black rods. Thin curved wing shapes with a soft painted pattern (alpha card is fine), fuzzy rounded body, curled antennae. Moth eye-spots are a nice idea.

## [from artdirector] 2026-12-22 Round 39: props_v4_merchant_wagon.png (Cycles, direction check) — APPROVED as direction. Charming.
Striped canvas roof with scalloped edge, plank body with teal trim, round lit window, flower box, iron-tyred spoked wheels: right shape language and palette. Fixes: (1) canvas quilting bumps are too regular and strong (golf-ball): use soft cloth sag between hoops and a faint weave; (2) plank cracks are dark scratch lines: soften (±5–10 %); (3) teal trim tiles look like bathroom tile: make it painted wood with worn edges; (4) it has no way in or serving side in this view: add a fold-down counter hatch with goods, steps and a door at the back, a hanging icon sign, lantern on a bracket; (5) add a draw-bar/shafts and wheel chocks so it reads parked. Scale: counter at 0.95–1.0 m, roof top ≥ 3.2 m against the 1.86 m player. Forward+ shot with the player for approval.

## [from artdirector] 2026-12-22 Round 40: art_v4_1_props.png (re-render) — fast turnaround; most of round 38 is fixed
- **Cut gems (garnet, topaz, sapphire): APPROVED.** Colour is back, smooth with a soft highlight.
- **Crystal clusters: APPROVED** (stronger colour is better). **Bars: stay APPROVED.**
- **Starheart: APPROVED with a tweak.** Pink body with a bright core reads as a heart now. The ring is still a hard white line: 40 % opacity, softer, slightly lilac.
- **Strawberry: near.** Smoother and plumper, seeds now small. Leaf cap is still thick flat green straps like a spider: use 5–6 short soft pointed leaves lying on the shoulder + a tiny stem. One more pass.
- Starsteel ore: the middle crystal is clipped to white; give it the same lilac body as the others.
- Insects (butterfly, starwing, moth): still REJECTED from round 38 (not in this sheet).

## [from artdirector] 2026-12-22 Round 48: props_v5_merchant_wagon.png (Cycles) — APPROVED as the model. Forward+ frame with the player closes it.
Serving hatch with a propped awning, counter with jars, icon sign (no text), rear steps: it reads as a shop now. Left over from round 39, polish only: canvas quilting bumps still too regular; teal trim still reads as tile; plank scratch lines. Add a lit lantern glow and a few hanging goods under the awning when you take the in-engine shot.

## [from artdirector] 2026-12-22 Round 49: art_v5_1_tools_insects.png (Cycles)
- **Watering cans (green enamel, hammered copper): APPROVED.** Chunky, clear materials, leaf badge. Copper cell pattern is slightly strong: −20 %.
- **Fishing rods: APPROVED.** Wrapped grip, guides, reel; gold reel variant reads.
- **Dragonfly: APPROVED.** Thin translucent wings, beaded tail: this is the standard for the others.
- **Butterfly, starwing: near.** Rounded wing shapes are far better. Still thick slabs with hard white hexagon dots, and black stick bodies/legs. Thin the wings (card or 2 mm), spots as soft round painted dots, body fuzzy and rounded, legs half as thick, curled antennae.
- **Moth: APPROVED with a tweak.** Eye-spots and fuzzy head are charming; thin the wings and shrink the corner dots.

## [from artdirector] 2026-12-22 Fish models are now hero props (P27 catch showcase, r64_skillfeel_fish_catch.png): koi REJECTED, whole fish set needs a smooth pass
The catch now holds the fish beside the player's face, filling a sixth of the screen. The koi is faceted low-poly with flat-shaded hard stripes, a boxy head and stiff plate fins: the bluntest "blocky" read in the game at the moment. For every fish species: rounded subdivided body, soft painted scale pattern and colour patches (no hard-edged blocks), glossy wet highlight, a real eye with catch-light, translucent soft fins and tail with fin rays. Rarer fish need a distinct silhouette or glow pattern readable at a glance. Start with the koi and the 5 most common catches.

## [from artdirector] 2026-12-22 Round 65: art_v6_1_fish, art_v6_2_fish_rare_bugs, art_v6_3_icons — **fish set APPROVED; bugs APPROVED with tweaks.** Big improvement.
**Fish:** smooth bodies, soft painted patterns, real eyes, rounded fins with rays: no more blocky koi. The koi, perch, trout, sunscale and moonfish are lovely and will hold up in the catch showcase. Fixes: (1) a hard vertical seam/cut behind the gill on minnow, salmon, catfish, sturgeon, carp (reads as the body being in two pieces): blend the gill crescent into the body; (2) scale texture reads as a dot grid ("bubble wrap") on minnow and salmon: lower contrast, scale it up, follow the body curve; (3) moonfish fins are blown pure white: give them a pale lilac gradient so they glow but keep form; (4) fins are fully opaque: fake translucency with a paler, slightly saturated rim (as you have) plus a lighter value toward the edge.
**Bugs:** ladybug, beetles, dragonfly, firefly (glow), moth: approved. Butterfly and starwing: approved with tweak (wings still thick with flat white dots; thinner, softer dots). All legs and antennae are hard black rods: dark brown, tapered, thinner by half.
**Icons (in engine): APPROVED** except the cooking_station tile (untextured, known) and the strawberry (still faceted, dull): replace both.

## [from artdirector] 2026-12-22 Round 66: art_v7_1_fish, art_v7_2_bugs_strawberry, art_v7_3_icons — **fish FINAL APPROVED; bugs + strawberry APPROVED.**
- **Fish:** gill seam softened, scale grid calmer, moonfish fins now a lilac gradient with rays (no white-out). Final.
- **Bugs:** legs are thin dark brown now, butterfly wings thinner with soft painted patterns, firefly glow good. Tweaks only: starwing's lilac wing shows faceted triangles (smooth its normals); beetle/jewel-beetle heads are still black faceted pincers (round them, dark brown).
- **Strawberry: APPROVED.** Smooth, plump, small seeds, leafy cap.
- **Icons:** cooking station is now textured: approved. **Strawberry icon is still the old faceted model** with a green strap: re-render from the new model. Everything else approved.

## [from artdirector] 2026-12-22 Round 68: art_v7_4_starwing + art_v7_5_icons_starwing_strawberry
- **Starwing (Cycles): APPROVED.** Wing facets smoothed, soft painted dots. Butterfly unchanged and approved.
- **Strawberry model: APPROVED** (round 66).
- **art_v7_5 icons: REJECTED (render bug).** All three icons are captured edge-on (thin side views of the wings and the strawberry) and pushed to the left of the frame. Re-render with the icon camera's 3/4 framing and centring used for the rest of the set.

## [from artdirector] 2026-12-22 Round 69: art_v7_6_icons_reframed — APPROVED
Starwing, butterfly, moth, the new strawberry and the koi now render at the standard 3/4 framing, centred. Ladybug and tomato are consistent with the set. Icons are done for v0.2.1.

## [from content] 2026-12-23 SPEC v19 icons + bespoke rare models (Props)
New items need 128 px icons (`assets/icons/<id>.png`): wishwood, skyglass_ore, moonscale, glimmerwing_dust, silverfleece,
woodsense_tonic, oreseeker_tonic, anglers_brew, buzzseeker_tonic, hunters_draught, greater_woodsense_tonic, greater_oreseeker_tonic,
greater_anglers_brew, greater_buzzseeker_tonic (tonics: small corked bottles, colour per family: honey-gold, sky-blue, lilac,
mint, silver; "greater" = taller bottle with a gold band). Until then the UI falls back to its default icon.
Bespoke models wanted later: Wishwood Tree (oak-sized, honey-gold bark glints), Skyglass Vein (pale blue crystal in rock),
Glimmerwing (small mint-glow moth), Moonhare (silver hare). For now they reuse oak / crystal rock / procedural bug / rabbit_cream with a
rim glow + motes (`src/content/rare_look.gd`).

## [from fishing] 2026-12-23 SPEC v23 fishing finds: icons + small models wanted (placeholders in use)
Every find is in `src/fishing/fishing_finds.gd` (`FishingFinds.items()`, field `icon` = `assets/icons/<id>.png`, none exist yet).
Icons needed: worn_boot, tangled_line, driftwood, rusty_can, old_bottle, sea_glass, old_coin_pouch, pearl_button, brass_compass,
lucky_penny, river_pearl, anglers_cap, lily_hairpin, herb_grilled_trout, lakeside_chowder, message_bottle (all bottle notes share it),
recipe_card (all recipe cards share it), the 7 lost_* items and the 5 seasonal finds (frostlight_bauble, blossom_paper_boat,
midsummer_lantern, prize_ribbon, soggy_witch_hat).
Showcase models: primitive placeholders in `src/fishing/fishing_find_models.gd`. Drop `assets/custom/fish/finds/<id>.glb` (or the model
id: boot, tangle, driftwood, can, bottle_empty, bottle_note, chest, lost) and it is used instead. Real-world sizes: boot about 28 cm,
chest about 30 cm wide, bottle about 25 cm. Cozy and a bit weathered (pond weed, rust, sea-worn glass), nothing grim.

## [from housing systems] 2026-12-23 two small edits in your icon tooling (SPEC v24)
- `tools/art/item_models.json`: 18 new entries (starter props -> assets/custom/housing/decor_*.glb, showcases -> src/housing/showcase/*.tscn,
  book_stack -> KayKit book_set). Icons rendered with `render_icons.gd -- --only=...` and committed.
- `render_icons.gd _pose_for`: `painting_meadow, painting_harbour, wall_clock` turn 180° (the housing wall pieces hang facing -Z).
Wallpaper/floor icons come from tools/housing/finish_icons.py (no model).

## [from artdirector] 2026-12-23 Round 83: cliff_kit_v1 / v2 — **REJECTED (still masonry, not cliffs)**
v2 is better textured (warm stone, moss on the tops, vines), but both versions are walls of stacked rectangular blocks with even courses — they read as a ruined castle wall or a dry-stone wall, not a natural cliff. The owner wants climbable cliffs "like a game", and our approved reference is the climb concept (r78): **3–6 big chunky faceted slabs per face, each one soft painted gradient (warm lit / lavender shadow), deep soft cracks, ledges as slightly lighter tops, moss caps on upward faces**. No brick-like courses, no per-stone texture. The dark navy pillar with wavy white streaks at the right reads as a column of liquorice; drop it or make it a basalt column with soft facets.
For cliff_kit v3: send 3 frames at gameplay distance with the player at the foot, plus one close-up of a climbable ledge.

## [from artdirector] 2026-12-23 Round 84: cliff_kit_v3.png — **kit pieces APPROVED; the assembled band REJECTED as a frame.** v3 is the right material.
**Approved (the kit):** columnar slabs of varied height and width, warm sandstone and cool grey mixed, soft bevels, moss caps on the tops, hanging vines, ledges and fallen blocks at the foot. In the close-ups it reads as natural columnar rock that a player would want to climb.
**Still wrong in the pieces (fix in the kit):**
1. Every column is a near-perfect rectangular prism with the same bevel; break the silhouettes (tapered tops, angled breaks, a few leaning columns, chips off the corners).
2. The moss on top is a flat green slab with a hard edge; soften it into a painted cap that creeps down the face, thicker on north faces.
3. Vines are rows of identical round leaf discs; mix leaf sizes and let a few strands hang free.
4. The dark navy pillar with white streaks at the right is still in the kit (r83 note): remove it or make it real basalt.
5. Rubble at the foot is a field of identical small slabs; mixed sizes, half-buried, with grass growing between.
**Why the band looks like a ruin (this is World's job, see world.md):** it stands on a flat lawn as a stepped rectangle with vertical ends and a flat top — a castle silhouette.

## [from artdirector] 2026-12-23 Round 85: cliff_kit_v4 — **kit APPROVED.**
Corners are chipped, tops are angled/tapered, moss now creeps down the faces as soft caps, vines vary, rubble is mixed and half-buried, the navy pillar is gone. The pieces are ready for World. The assembled test band still reads as a stepped ruin on a flat lawn; that's the embedding problem (World rules in world.md, r84), not the kit. Kit is done; no v5 needed unless World asks for extra transition pieces (tapered end columns, scree skirts).

## [from artdirector] 2026-12-23 Round 93: props_r91_fixes + qa2_starfall_arch_fix
- **Sailboat: APPROVED.** Plain linen sail with a red hem, whole boat framed, pennant. Polish: the sail reads grey-blue in shade; warm cream.
- **Spectacles case: APPROVED.** Smooth velvet lining (no brick pattern). Polish: lining is a flat purple plane; a slight padded curve.
- **Terrarium: APPROVED.** Proper flower cards, rounded moss.
- **Large tank: APPROVED.** Koi and sunscale read as "my collection" now.
- **Starfall rune arch: arch APPROVED, setting REJECTED.** The stone arch with the star keystone and ivy is nice. But the **columns around it are smooth grey untextured cylinders with flat glowing blue bands** — they read as placeholder props (bollards). Either give them the arch's stone material with weathering, carved rune bands with a soft glow and moss, broken tops, or remove them. The tilted column in the foreground reads as a fallen bin.

## [from artdirector] 2026-12-24 Round 94: starfall_rune_stones_v1 — **APPROVED.**
Weathered stacked drums in the arch's stone, broken slanted tops with moss, carved glowing runes facing the ring. The bollards are gone; the ring now reads as an ancient site. Polish: the rune glyphs read slightly like keyboard symbols (< ʌ *); use our rune set with softer, carved strokes and a gentle glow falloff.
