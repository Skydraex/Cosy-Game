# Art review board (Art Director) — bar: team/STYLE_GUIDE.md
Status: REJECTED → IN PROGRESS → APPROVED. Images in team/review/img/ (r0 = before overhaul).

| asset group | owner | status | latest review image | notes |
|---|---|---|---|---|
| Shaders (toon/building/foliage/stone) | lookdev | REJECTED | r0_env_buildings.png | clay: no maps, pastel wash, white haze; needs PBR maps + spec + AO |
| Texture library | materials | **APPROVED** (except 5 small fixes) | r9_materials_2b..6b.png | softness pass matches the board; fix foundation/flagstone moss, maple/elder bark, metal blotches, painted-plank stains, forest_floor |
| Buildings — bakery (HERO) | lookdev | **APPROVED** | r12_env_v2_2_bakery_cycles.png | Godot re-verify in plaza shot |
| Buildings — cottage_rose (HERO) | lookdev | IN PROGRESS (near) | r9_cottage_v2_2.png | sage now; too much green, sharp tile tips, needs wobble |
| Buildings — rollout (21) | lookdev | IN PROGRESS (geometry approved) | r12_env_v2_2_rollout_cycles.png | desaturate roofs, warm stone, greenhouse glass |
| Trees (HERO: oak) | lookdev | **APPROVED under Forward+** (oak, birch, scenery broadleaf, scenery fir); willow near; short fir rejected | r42_env_v2_5_fp_trees_contact.png | oak 9.3 m → 14–17 m; 3-tone canopy; dark cores |
| Rocks/ore | lookdev | REJECTED | r0_env_rocks.png | untextured |
| Decor | lookdev | IN PROGRESS | r6_env_v2_1_plaza_decor_cycles.png | APPROVED: lamp_globe, topiary x3, iron_railing, raised_bed, urn_planter. Fountain: water shader needed. Rest of decor: retexture |
| Starter house + rooms | housing | IN PROGRESS | r7_housing_v2_2.png, _3, _5, _6 | exterior textured (good); plaster blotches, choppy floor, bare interiors, flat big thatch roof |
| Props: axe, pickaxe, chest, fence_gate, workbench, sign, lamp_post, scarecrow, logs, pie, potato, plank, ladybug | art | **APPROVED** | r4_art_v2_1.png, r4_art_v2_2.png | textured, planks/bands/nails |
| Props: watering_can, bug_net, fishing_rod, crops, fish, bars, butterfly, soil | art | IN PROGRESS | r4_art_v2_*.png | faceted / unfinished, fix list sent |
| Characters — player (HERO) | charart | IN PROGRESS (v2) | r4_charart_lineup_v2.png | proportions APPROVED (6.2–6.5 heads); faces semi-real, helmet hair, broken trim bands, floating collars |
| Characters — faces v3 (owner rejected v2) | charart | REJECTED (round 4) | r10_charart_faces_v3_4.png | hair direction now right; eyes (no lid/lash kit), neutral mouth, helmet top, box brows remain |
| Wildlife | wildlife | IN PROGRESS | r1_wildlife.png | shapes pass; needs fur/feather texture |
| World: lake shore (HERO), plaza, terrain | world | **IN PROGRESS, near (round 63): meadow 9/12, plaza 8/12 with real player + close camera**; home-gate stand-in REJECTED (ref_24-like) | r63_world_v4_fp_meadow.png, r63_world_v4_fp_plaza_golden.png | grass blades huge/pale; hard path edge; topiary blocks fountain; flat pad; ring plan; hearth white blob |

**20 Dec re-brief:** the owner's reference board (team/review/references, STYLE_GUIDE §0) is now the bar. Earlier approvals of textures
and props stand for *geometry/form* only; their textures must pass a **softness** re-check (no ink outlines, ±5–10 % variation,
soft highlights) before final approval.

## Snapshot at end of AD run 1 (20 Dec, ~16:05)
APPROVED: texture library (bar 5 small fixes) · plaza decor (lamp_globe, topiaries, railing, raised bed, urn) · roof-tile construction ·
props (axe, pickaxe, chest, gate, workbench, sign, lamp post, scarecrow, logs, pie, potato, plank, ladybug, watering cans, bug nets) ·
icon set · character body proportions (6.2–6.5 heads).
IN PROGRESS (near): bakery, cottage_rose, trees, housing exterior. IN PROGRESS: building rollout, housing interiors/big roof, wildlife fur,
crops/fish/bars, fountain water. REJECTED: faces (round 4: eyes/mouth/brows/hair top), world plaza+lake (no submission yet).
| Plaza vignette (Godot) | lookdev+world | IN PROGRESS | r12_env_v2_2_plaza_godot.png | layout right; stale decor, opaque fountain, lime cobble, no grass, flat light |
| Hair kit (8 styles) | hairkit | **8/8 APPROVED (final)** | r13_hairkit_3.png, r16_hairkit_6.png | polish only: crop back gap, groove depth on pale colours. Owner sheet to be re-rendered on the new face. Hat fit→charart |
| Eye/face kit (TOP PRIORITY) | eye&face specialist | **Round 6 APPROVED IN CYCLES (checklist + D1–D6); shape LOCKED.** Final sign-off needs Godot Forward+ on all builds | r37_eyekit_6_bust.png, r37_eyekit_6.png, r37_eyekit_6_expressions.png | polish: brow weight, lower-lip centre; expressions: teeth bar, sad/smirk too weak, look_u/look_d broken, blink seam |
| Hair sway (long curls) | hairkit | APPROVED (playtest) | hairkit_4_sway_long_curls.gif | extend to long waves, braids, bun strands, straight |
| Furniture set v4 | housing | **5/6 APPROVED** | r20_housing_v4_furniture_sheet.png | approved: dresser, table, chair, lamp(tweak), bed(tweak: quilt thickness, pillow). Armchair near: piping, weave, patterned cushion |
| Starter interior v3 | housing | REJECTED (round 15) | r15_housing_v3_starter_interior.png | shell good; chibi placeholder in shot, plastic KayKit furniture, thin clutter, flat light |
| Interior decor sheet v3 | housing | PARTLY APPROVED | r15_housing_v3_decor_sheet.png | approved: shelf, herbs, frames, rug(tweak). Rejected: pixel paintings, clay hydrangea leaves |
| Props: gems, ore, bars, tomato/strawberry (soft pass) | art | IN PROGRESS (round 21) | r21_art_v3_1_soft_props.png | approved: cut gems(tweak), ores, tomato, jade. Rejected: bars (regressed to smooth plastic), crystal clusters, starheart, strawberry |
| Face customisation layer + creator UI | facecustom | UI APPROVED; layer ~80 % approved on the OLD head (round 51); **must be re-submitted on the kit head under Forward+** | r51_facecustom_r3_1..4 | open: outer V, deep-tone sockets, lashes, gloss bar, creator preview camera/exposure; iris blank on kit head (r50) |
| Hair material in Godot | hairkit+lookdev | REJECTED in-engine | r19_facecustom_1_presets.png | edge streaks, bald hairline patch, no sheen (Cycles approvals stand) |
| Starter interior v5 (furnished, eye height) | housing | **APPROVED for the playtest under Forward+ with player in frame** (round 46) | r46_housing_v5_starter_interior_2.png (prettier no-player version: r38_housing_v5_starter_interior_2.png) | Forward+ washes the fabrics pale; lie-down anchor rejected (face-down, diagonal, boots on; bed too short); sit anchor near |
| Hair sway in Godot (long curls) | hairkit | **APPROVED in-engine** | r31_hairkit_7_sway_ingame_long_curls.png | cap back-swing, face collision; hair material reads matte here (good) |
| Player outfits in Godot (sweater set, dress + apron) | wardrobe | **APPROVED for the next build under Forward+ (round 56)** | r56_wardrobe_1.png | stiff apron/skirt in run and jump, flat fabric read, builds look alike, hat row on old face |
| Hair sway in Godot (braided pigtails) | hairkit | APPROVED in-engine (2 fixes) | r32_hairkit_7_sway_ingame_braids.png | last-joint hook kink; braid crosses the face on sharp turns |
| Plaza vignette v2_3 (Godot) | lookdev | Direction APPROVED (best env frame yet); NOT final | r33_env_v2_3_plaza_golden_godot.png, r33_env_v2_3_plaza_close_godot.png | needs Forward+ + player for scale, grass/terrain, sky clouds, bigger fountain + trees, building scale check |
| Buildings rollout v2_3 (Godot) | lookdev | Direction APPROVED for general store, blacksmith, florist; scale UNVERIFIED | r33_env_v2_3_buildings_godot.png, r33_env_v2_3_general_store_godot.png | no player in frame; black debug text on ground; single-storey eaves look low |

**ENV_BRIEF.md adopted as binding 20 Dec 19:55** (STYLE_GUIDE §12a.2). Environment shots are scored on its §8 12-point checklist with the gameplay camera, Forward+, player in frame.

## OWNER PLAYTEST v0.1 TRACKER (P1–P29, team/PLAYTEST_FEEDBACK_v0.1.md). Closed only on a Forward+ shot with the player in frame (or producer-confirmed test for gameplay items).
| # | issue | owner team | art gate? | status | evidence |
|---|---|---|---|---|---|
| P1 | slim body: face mesh falls to the floor | facecustom + eye&face | yes | **CLOSED (r65): face attached on all builds in walk, run, turn and in the creator** | r65_facekit_motion_contact.png |
| P2 | sturdy body: dress waist warped | wardrobe | yes | **FIXED, verified under Forward+ on slim/sturdy/elder/child, idle + run (round 56)** | r56_wardrobe_1.png |
| P3 | creator preview keeps moving | UI | check | IN PROGRESS: still idle pose exists (r59); not yet seen in the creator | r59_movement_2.png |
| P4 | black sketch lines from sun / around valley | lookdev + world | yes | **CLOSED on visual evidence (r77): none in dawn or quarry-eve Forward+ frames**; owner to confirm in build | r77_world_v6_fp_p4_quarry_eve.png |
| P5 | can move while lying in bed | farm/player | no | Lie pose APPROVED on all 4 builds (r68); moving-while-lying not verified | r68_housing_v7_anchor_lie_top_4builds.png |
| P6 | movement too bouncy | movement + animation polish | yes | **Core locomotion approved (r94): feet pinned, no pops, level head** — owner to confirm in play | r94_anim_r1_a.png |
| P7 | instanced home plots + visit board | home plots | yes (plot look) | OPEN | — |
| P8 | world a little bare (animals fine) | world/wildlife | yes | OPEN | — |
| P9 | hair clips through hats; bald patches | hair + wardrobe | yes | **CLOSED (r69): straw hat reseated and approved; all hats and builds clean.** Straw hat may show in the creator; needs a straw material | r69_hairkit_12_fp.png |
| P10 | quests stop after farm placed | quests | no | OPEN | — |
| P11 | X close button does nothing | UI | no | OPEN | — |
| P12 | floating lights (trading post) | social + world | yes | OPEN | — |
| P13 | chatting villagers overlap | NPC | no | OPEN | — |
| P14 | gazebo too small; mirror dead; ledger no collision | world + lookdev | yes (scale) | IN PROGRESS: **mirror reflects the player in the tailor (r62)**; booth dropped for the tailor shop; ledger collision not seen | r61_interiors_store_tailor_tavern_kitchen_contact.png |
| P15 | big beautiful fountain, cozy centre | world + lookdev | yes | r87: square rebuilt, layout approved; needs life + hearth fire | r87_village_v35_after_bakery_21_5.jpg |
| P16 | general art uplift (character, movement, clothing) | all art | yes | OPEN | — |
| P17 | creator: breathing bounce | UI + movement | check | IN PROGRESS: still idle pose approved (r59); not yet seen in the creator | r59_movement_2.png |
| P18 | floating text on station signs | stations + lookdev + UI | yes | IN PROGRESS: icon sign approved under Forward+ (r42); stations not yet using it in the world | r42_env_v2_5_fp_props_contact.png |
| P19 | SCALE: buildings ≈ character height | world + systems | yes | **CLOSED (r73): street + plaza frames at 12/12 with the player** | r73_world_contact.png |
| P20 | terrain needs a lot of work | world | yes | **Near close (r73): street steps 12/12, plaza dais** | r73_world_v5_fp_street_steps.png |
| P21 | grass bare bones | world + lookdev | yes | IN PROGRESS: ground now covered (r63) but blades huge, pale and spiky | r63_world_v4_fp_meadow.png |
| P22 | overall polish/density | all env | yes | r87: square rebuilt, layout approved; needs life + hearth fire | r87_village_v35_after_bakery_21_5.jpg |
| P23 | stuck in water; unstuck button; auto shore teleport | movement + world + water | check | IN PROGRESS, near: **swimming live and approved for v0.2 (r66)**; needs real-lake shot with shore slope; rescue/Unstuck reported in code | r66_skillfeel_swim.png |
| P24 | wisp path into water | events | no | OPEN | — |
| P25 | water shows squares; massive overhaul | water | yes (water_1_*) | **FIXED in Forward+ (verified round 36)**; polish open (reflection, night, top-down glint, waterfall edges) | r36_water_1_sunset.png, r36_water_1_shore.png (before: r36_water_1_before_fp_shore.png) |
| P26 | gathering/fishing animations need much more work | skill-feel | yes | IN PROGRESS (r52): direction approved, video needed | r52_skillfeel_*.png |
| P27 | fishing catch: show the fish in hand, no card | skill-feel + art | yes | **DONE (r66): fish at her side, halo behind, smooth koi**; glow on hand is polish | r66_skillfeel_fish_catch.png |
| P28 | tree cutting: real reactions and fall | skill-feel | yes | **DONE (r71): notch decal grows per hit, lean, fall, 3 logs** | r71_skillfeel_notch.png, r71_skillfeel_chop.png |
| P29 | node health bar, tool strength | skill-feel + UI | yes | **CLOSED on art (r84): bar placed, rimmed, juiced** | r84_skillfeel_bar_node.png |
| Face expression keys (round 7) | eye&face specialist | 14/16 APPROVED (Cycles) | r44_eyekit_7_expressions.png | open: look_u grey pupil, look_d pupil size, blink lid wrinkles, lumpy teeth edge |
| Water overhaul (Forward+) | water | **APPROVED (round 58): lake reflection, night + moon path, top-down glint, waterfall, river, shore, swim rings/wake, fountain water** | r58_water_2_lake.png, r58_water_2_night_moon.png, r58_water_2_fountain_offer.png | only polish left; wet sand/plunge rocks/shore slope are World's |

**22 Dec: owner village refs ref_23/ref_24 adopted (STYLE_GUIDE §0, V1–V9).** Environment frames are judged on ENV_BRIEF §8 + V1–V9.
| Forward+ spawn frame (20 Dec) | all | **ALARM** | r37_env_v2_4_world_forwardplus_spawn.png | under Forward+ every character renders as a bare untextured body with no hair, face or clothes; overlapping floating name labels; KayKit tent and stalls; scale-tiled mountains. Must be re-shot on the current build |
| Hair chunky/graphic-tip pass | hairkit | Direction APPROVED (Cycles) | r38_hairkit_8_chunky.png | needle tips, pale blond has no clump read; needs Godot Forward+ sheet on the new head (P9) |
| Lookdev v2_5 Forward+ set | lookdev | **APPROVED under Forward+:** grand fountain, plaza kit vignette, oak, birch, scenery_broadleaf_a, scenery_fir, icon sign, mirror, lantern row. REJECTED: short fir, Hearth Gate (too close to owner ref_24 silhouette: redesign as stone arch + gatehouse). Willow near | r42_env_v2_5_fp_plaza_fountain.png, r42_env_v2_5_fp_plaza_golden.png, r42_env_v2_5_fp_trees_contact.png, r42_env_v2_5_fp_props_contact.png, r42_env_v2_5_fp_home_gate.png | blossom dither under Forward+, dark cores, one-tone canopies, oak height |
| Props v4 (bars, crystals, gems, insects) | art | bars, crystals, cut gems, starheart(tweak) APPROVED (Cycles); strawberry near; insects REJECTED | r40_art_v4_1_props.png, r38_art_v3_3_wings_strawberry.png | strawberry leaf cap; starheart ring; hex-slab insect wings |
| Merchant wagon | props | **Model APPROVED (Cycles)**; Forward+ with player pending | r48_props_v5_merchant_wagon.png | polish: canvas bumps, tile-like trim, scratch lines |
| Kit head in Godot Forward+ | eye&face + facecustom | **APPROVED IN ENGINE for the next build (round 54, slim 9/10): use_face_kit ON** | r54_eyekit_8_godot_fp.png (owner crop: r54_eyekit_8_owner_crop.png) | polish: flat tan skin, iris saturation, lids/liner to bust weight, brow texture, sturdy jaw, age variants. Hair fit and clothing tracked separately |
| Hair sway in Godot (long waves chunky, braids v2) | hairkit | APPROVED (compat, direction) | r45_hairkit_9_sway_ingame_long_waves.png, r45_hairkit_9_sway_ingame_braids.png | crown facets on long waves; Forward+ sheet on new head still needed (P9) |
| Hair under Forward+ (kit head) | hairkit | **APPROVED for the next build on slim (round 60)** | r60_hairkit_10_godot_forwardplus.png | straw hat rejected; undercut reads as a swim cap; blond temple flap; other builds owed |
| Smithy interior + exterior | interiors | IN PROGRESS (near) round 47 | r47_interiors_smithy_1_forge.png, r47_interiors_smithy_4_exterior.png | lit and coloured like the cottage: needs forge-lit mood, soot, stone floor, dressing, real fire; exterior roof flat maroon with flared corners (too close to ref_24 style), floating light blob |
| Tools + insects v5 | art | watering cans, rods, dragonfly, moth(tweak) APPROVED (Cycles); butterfly + starwing near | r49_art_v5_1_tools_insects.png | butterfly wings still thick slabs with hex dots, stick bodies |
| Lookdev v2_6 Forward+ set (storeys, heights) | lookdev | **APPROVED under Forward+:** bakery, florist, tavern, library (2-storey/landmark), oak 14 m, birch, tall fir, lantern row. Near: willow, hearth shrine. Wall lantern not judgeable | r55_env_v2_6_fp_contact_a.png, r55_env_v2_6_fp_contact_b.png | same-purple roofs, mauve bakery, busy tower stone + stub cap, blown lights |
| Camera default + movement pass 2 | movement | **APPROVED for the next build (round 59)** | r59_movement_2.png, r59_movement_2_course.gif | arms locked forward in walk/run (Animation), no foot plant on steps, idle is a held pose |
| Hearth Gate + terrain kit (round 61) | lookdev | Gate APPROVED (redesign); fountain_grand APPROVED; cliff/boulder/steps REJECTED | r61_env_v2_6_fp_home_gate.png, r61_env_v2_6_fp_gate_fountain_terrain.png | cliffs = cobble pillows; use big soft faceted planes |
| Shop interiors: store, tailor, tavern, kitchen | interiors | **Direction APPROVED, good for next build (round 62)** | r61_interiors_store_tailor_tavern_kitchen_contact.png | one orange wood everywhere, rooms look alike, teal armchairs, tavern floor bare, tavern exterior long box |
| Creator + kit face (Forward+) | facecustom | **PASS for v0.2 (r67): child no makeup/open/soft mouth; default skin warm peach; Rosebud + sturdy OK** | r67_facecustom_r65_creator_child.png, r67_facecustom_r65_creator_default.png | v0.2.1: child lower lid + child face variant; clamp adult lid cover 20–30 %; neck notch; show Outer V |
| Villager outfits + cloth sway | wardrobe | **APPROVED (r65)** | r65_wardrobe_2.png | trouser patch through work apron; villager short hair reads as swim cap (hairkit) |
| Fish set v6 + bugs | art | **APPROVED (r65)**; icons approved except cooking_station + strawberry | r65_art_v6_1_fish.png, r65_art_v6_2_fish_rare_bugs.png, r65_art_v6_3_icons.png | gill seam, dot-grid scales, blown moonfish fins, black rod legs |
| Housing v6 (ceiling, lie, sit) | housing | ceiling + interior APPROVED; lie APPROVED on 3 builds; sit near | r65_housing_v6_contact.png | floating cushion; child lie; sit frame clipped |
| Smithy (re-shoot) | interiors | **APPROVED for build (r65)** | r65_interiors_smithy_contact.png | even orange walls; green joints; door in frame |
| World v4 re-shoots | world | home gate APPROVED (10/12); plaza golden 9/12 showable WIP; night 8/12 not showable | r65_world_v4_fp_home_gate.png, r65_world_v4_fp_plaza_golden.png | ring plan, flat pad, no landmark, washed roofs, no window glow at night |
| World v5 (street, plaza pull-in, dais) | world | south street 11/12 + plaza golden 10/12 **OWNER-SHOWABLE (r66)**; plaza_dais frame rejected (floating lantern) | r66_world_v5_fp_south_street.png, r66_world_v5_fp_plaza_golden.png | white roof tint, hearth white-out, flat street, bare foreground cobble |
| Skill-feel round 66 (swim, catch, chop) | skill-feel | **swim + catch + chop APPROVED for v0.2** | r66_skillfeel_swim.png, r66_skillfeel_fish_catch.png, r66_skillfeel_chop.png | stroke reads as waving; glow on hand; white birch; no notch |
| Fish v7 + bugs + strawberry + icons | art | **fish FINAL; bugs + strawberry APPROVED (r66)** | r66_art_v7_1_fish.png, r66_art_v7_2_bugs_strawberry.png | strawberry icon still old; starwing facets |
| Shops re-shoot (store, tailor, kitchen, tavern ext.) | interiors | **APPROVED for v0.2 (r66)** | r66_interiors_shops_contact.png | store and tailor exteriors identical; store floor orange |
| Hair round 11 (all builds + short styles) | hairkit | **APPROVED (r68)**: grids on 4 builds; tousled crop, side part, pixie | r68_hairkit_11_short_styles_fp.png, r68_hairkit_11_grid_*_fp.png | straw hat floats; side part glossy; nape cut lines; blond straight washed out |
| Starwing + icons v7_5 + housing v7 | art / housing | starwing APPROVED; v7_5 icons REJECTED (edge-on render bug); lie (4 builds) + sit APPROVED | r68_art_v7_4_starwing.png, r68_housing_v7_anchor_lie_top_4builds.png | re-render icons at 3/4 |
| World v5 round 69 (plaza golden + night, street steps) | world | **plaza golden 11/12 + night 11/12 APPROVED**; steps approved, street-steps frame rejected (pole in centre) | r69_world_v5_fp_plaza_golden.png, r69_world_v5_fp_plaza_night.png | bare foreground cobble; blossom-tree plates; night hearth blob |
| Neck seam v0.2.1 | facecustom | **FIXED (r69)** on all builds, idle + motion | r69_facecustom_v021_neck_seam_before_after.png | — |
| Hair round 12 + straw hat | hairkit + wardrobe | **APPROVED (r69)**; straw hat may show in creator | r69_hairkit_12_fp.png | straw hat renders as blue cloth: needs woven straw material; undercut swim-cap |
| Icons reframed | art | **APPROVED (r69)** | r69_art_v7_6_icons_reframed.png | — |
| Wardrobe 3 (fabric at 3 m, sun hat, apron run) | wardrobe | **APPROVED (r70)**: fabric pass, straw sun hat, trouser patch fixed | r70_wardrobe_3.png | apron flares like a cape at full stride; beard on test character |
| Lids + Outer V (v0.2.1) | facecustom | **APPROVED (r70)**: lid cover 20–30 % on adult presets; Outer V soft (tweak: small leaks) | r70_facecustom_v021_lids_creator.png, r70_facecustom_v021_outer_v.png | child build now NPC-only (SPEC v15) |

**SPEC v15 (owner, 22 Dec): no child playable character.** Child faces, bodies and outfits are NPC-only (non-romanceable). Remove the child build from the player creator.
| Round 71 (child NPC face, Outer V, skill-feel, plaza) | eye&face, facecustom, skill-feel, world | **APPROVED**: Pip child NPC face; Outer V closed; notch, logs, breaststroke, catch glow; plaza golden 12/12 | r71_eyekit_child_pip_fp.png, r71_skillfeel_swim.png, r71_world_v5_fp_plaza_golden.png | child NPC lip tint: soft natural only; mining/fight/bug-catch/health-bar sheets not received |
| Wardrobe 4 (vest, raincoat, cloak, bloomers, rain + pointed hats) | wardrobe | **APPROVED (r72)**; apron swing fixed; default no beard/hat | r72_wardrobe_4.png | capelet → mid-chest (ruling: yes); raincoat mustard −10 % sat; cloak purple too dark |
| Birch bark + shop exteriors (r72) | lookdev / interiors | **birch bark APPROVED; store + tailor exteriors APPROVED** | r72_env_v2_7_fp_birch_notch.png, r72_shops_exteriors_contact.png | blossom crown frame not received; tailor roof to lilac |
| Round 73 (world re-shoots, lookdev v2.7, interiors, wardrobe 4b, Pip) | all | **APPROVED**: street steps 12/12, plaza night 12/12, dais 11/12; blossom crowns, birch, material merge (keep stone warm), tree LODs; forge, dice table, game panels, roof fix; wardrobe 4b; Pip (raise lip tint to 25–28 %) | r73_world_contact.png, r73_lookdev_contact.png, r73_interiors_contact.png | Pip temple fleck still in eyekit sheet; bakery roof white in plaza; blossom petal cards scatter |

## Mounts + gliders (design phase, SPEC v28/v29)
| asset group | owner | status | latest review image | notes |
|---|---|---|---|---|
| Mount concepts (pony, ram, badger, ox cart) + stables | mount concept designer | **Direction APPROVED (r74)**; ranking ram > cart > pony > badger; build order pony → ram → badger → cart | r74_mount_concept_riders.png, r74_mount_concept_scale_lineup.png | plush heads, tube legs, smooth fleece; pony needs aspirational upgrade; badger must read as a badger; stables in village style |
| Glider concepts | mount concept designer | **Direction APPROVED (r74)**: kite + leaf approved; owl frame + Dawnfeather shape rejected | r74_glider_concept_sheet.png | kite billow; wing needs a real wing shape |

| Round 74 misc | world, lookdev, wardrobe, eye/face | village green + plot clearing direction APPROVED, plot rose arch REJECTED (hex plates), bark-as-cobble on green; blossom trim near; low-poly kit APPROVED; wardrobe_5 APPROVED; Pip closed | r74_world_plot_green_blossom_contact.png, r74_wardrobe_5_p34.png | — |
| Mount + glider concepts v2 | mount concept designer | **APPROVED (r75)**: pony, ram (fleece too busy), badger (spiky back), ox cart, lineup, stables; kite, leaf, owl (near), Dawnfeather | r75_mount_concept_v2_riders.png, r75_mount_concept_v2_stables.png, r75_glider_concept_v2_sheet.png | owner-showable with rough-concept caption |
| UI v0.2.2 professional pass | ui | **Character screen + fonts APPROVED (r76)**; HUD + wardrobe fixes | r76_ui_v022_fp_1600x900_character.jpg | old level-up banner, sticker chat text, grey compass, KK debug caption, wardrobe tab wrap, only feminine bodies listed, 4 accent colours |
| Fishing pools + finds v23 | fishing | pools APPROVED; finds frames REJECTED (KayKit knight, flat chest/bottle props) | r76_fishing_v23_pools.jpg | re-shoot finds on v2 player |
| Render lighting stack (262cd6ce), speech bubbles P46 (c0385200), roof overlays (bd9eedd0) | render / interiors / lookdev | NOT REVIEWED: no images posted | — | need before/after frames |
| Lantern Dice/Pairs polish (P30) | interiors | **APPROVED for v0.2.2 (r77)** | r77_interiors_table_dice_flame.png | text over meter; empty lantern meter; tick score bars; placeholder portraits |
| P46 speech bubbles indoors | interiors | **APPROVED (r77)** | r77_interiors_bubble_indoors.png | — |
| World v6 lanes + P4 | world | path_out, meadow_lane, quarry_lane, quarry_eve APPROVED; dawn frame rejected (lamp post in camera) | r77_world_v6_contact.png | grass blades oversized everywhere |
| Body lineup v25 (fem/masc) | charart body lead | bodies APPROVED; **masculine heads REJECTED (feminine face on male bodies)** | r77_body_v25_lineup_idle.png | male face per FACE_BRIEF male column; elder age cues |
| hv24 aquarium/bughouse/decor, progression v24, fish finds | housing, progression, fishing | models + codex UI + finds APPROVED; frames with KayKit knight + letter-placeholder decor icons REJECTED | r77_hv24_props_progression_contact.png | — |
| Wardrobe 6 masculine | wardrobe | elder shirt+robe trousers + sturdy tee APPROVED; apron smock + twirl kilt REJECTED (feminine garments re-fit) | r78_wardrobe_6_masc.png | masculine counterparts need masculine silhouettes |
| Emotes v30 (wheel, editor, stickers, poses) | emotes | wheel + editor + stickers APPROVED; poses direction approved, need more personality + face keys | r78_emotes_wheel_1.png, r78_emotes_art_stickers_icons.png | idle in/out arms-out; push key poses 30 %; cute poses need head tilt/hip; sit splayed |
| Lookdev v2.9 (doors P48, roof10, garden arch, maple, blossom) | lookdev | doors, roof overlay, garden arch, maple APPROVED; blossom crown near (3rd pass) | r78_lookdev_contact.png | royal-blue door, mint door leaves |
| Climb concept + 800 m layout | mounts / world | **direction APPROVED (r78)** | r78_climb_concept_v1.png, r78_world_800m_layout_sketch.png | cliff slab language → Lookdev cliff kit; village-view perches |
| UI v0.2.2 r2 | ui | **APPROVED (r78)**: masc/fem body choice now present | r78_ui_r2_contact.png | KK debug caption; empty clock circle |
| Low-poly floor/ceiling, hv24 re-shoot, decor icons, fish finds v2, titles | housing/fishing/progression | **APPROVED (r78)** | r78_props_progression_contact.png | cyan dots on finds; locked titles share glyphs |
| Fishing aim/finds/pools v2 | fishing | **APPROVED (r79)** on the v2 player | r79_fishing_v23_finds_v2.jpg | glow on cheek; tray-flat holds; hard landing ring; ping-pong bubbles |
| Masculine face layer (987d0597) | face artist | NOT REVIEWED: no lineup frame posted | — | asked for face_masc_lineup_*.png |
| Blossom crown (617e8f3c), fish finds sheet | lookdev / fishing | NOT VERIFIED: images predate the fixes | — | re-render requested |
| Lantern Dice r77 polish (P30) | interiors | **APPROVED, owner-showable (r80)** | r80_interiors_dice_contact.png, r80_interiors_table_dice_flame.png | win caption overlaps bar; gust smoke; player pose |
| Wardrobe 6b masculine | wardrobe | smock + sturdy tee APPROVED; kilt APPROVED with fixes | r80_wardrobe_6b_masc.png | ragged kilt hem, few pleats, smock sway |
| Fish finds sheet v2 (re-render) | fishing | **APPROVED (r80)** | r80_props_fish_finds_v2.png | can lid |
| Node health bar v2 | skill-feel | **look APPROVED; placement = NODE, lowered (r80)**; strike + player rejected | r80_skillfeel_bar_node.png | bar too high; hint text too small; stone texture on elder trunk (Lookdev) |
| Emote pose pass (8b5fb1e5), blossom crown (617e8f3c) | emotes / lookdev | NOT REVIEWED: no new renders | — | requested |
| Emote pose pass (r78 shots) | emotes | **poses APPROVED for v0.2.2 (r81)**; wheel + editor polish approved | r81_emotes_strips_contact.png | sit still splayed (must fix); figures clipped by tile edges; masc figure not masculine; bow too deep |
| Blossom crown v2.10 | lookdev | **APPROVED (r81)** | r81_env_v2_10_fp_blossom_crown.png | square branch tips; trunk seam ring |
| Masculine face kits (r78_face_masc_*) | face artist + eye/face | **APPROVED as male base (r82)**; push jaw/brow/eyes one step | r82_r78_face_masc_vs_fem.png | soft + young; masc short hair REJECTED (hairkit); Brann beard edges |
| Lantern Dice across-the-table camera | interiors | **APPROVED, owner-showable (r82)** | r82_interiors_table_dice_win.png | blank card dice; confetti over lantern; stray steam blob; opponent off-screen |
| Wardrobe 6c masc (kilt) | wardrobe | **APPROVED (r82)** | r82_wardrobe_6c_masc.png | — |
| P64 scale pass + P65 rocks | content | scale APPROVED (r83); ore hex patches, speck bugs, forage grass patch; P65 not reviewable (heatmaps only) | r83_p64_p65_contact.png | — |
| Body P49 masc fit + relaxed hands | body | **APPROVED (r83)** | r83_body_grass_contact.png | re-shoot owner's beard+cloak creator combo |
| World P72 distant grass, v32 folly perch | world | **grass APPROVED, owner-showable**; perch direction approved; north cliff blockout only | r83_world_p72_grass_far_path_out.png | near grass uniform; flat cloud band |
| Emotes P69 clips + badges | emotes | badges **APPROVED**; clips direction approved but rendered on grey alien mannequin (not reviewable for sign-off); sit framed without legs | r83_emotes_badges.png, r83_emotes_p69b_strips.png | re-render on in-game character |
| Cliff kit v1/v2 | art/props | **REJECTED (r83)**: masonry blocks, not cliffs | r83_cliff_world_contact.png | big soft slabs per climb concept |
| Housing P71 night lamps, Wardrobe P49 layering, cliff kit v3 | housing/wardrobe/art | NOT POSTED | — | — |
| Cliff kit v3 | art/props | kit pieces APPROVED (r84); assembled band reads as ruin → World embedding rules | r84_cliff_kit_v3.png | rectangular prisms, flat moss, disc vines, navy pillar |
| Village square v35 plan | world | **plan APPROVED (r84)** | r84_village_square_v35_plan.png | blossom canopy over tailor line; hearth collision fence; need Forward+ build shots |
| Wardrobe P49 layering | wardrobe | **clipping FIXED (r84)**; hooded cloak design REJECTED; Brann beard REJECTED | r84_wardrobe_p49_before_after.png, r84_wardrobe_p49_sweep_masc.png | cloak = black bib + shirt band |
| Skill-feel P68 node bar juice | skill-feel | **APPROVED (r84)** | r84_skillfeel_bar_node.png | big pale flash card; white cube chips |
| Housing P71 night lamps | housing | NOT POSTED | — | — |
| Emotes p69_fwd (dressed, Forward+) | emotes | **NOT approved as a set (r85)**: 7 approved, 5 near, 5 rejected (clap, cool, heart, cute, sit_down) | r85_emotes_fwd_1.png | hands-at-chest sameness, stiff arms, no weight shift, sumo-squat sit transition; need 720 px single-character renders |
| Emote badges (hello) | emotes | **APPROVED, owner-showable (r85)** | r85_emotes_badges.png | — |
| Cliff kit v4 | art/props | **kit APPROVED (r85)** | r85_cliff_kit_v4.png | embedding is World's |
| Body owner combo r83 | body | **clipping CLOSED (r85)**; cloak design still fails (hide cloak) | r85_body_combo_hv_lamps.png | — |
| Housing P71 night lamps | housing | **REJECTED (r85)**: room daylight-bright at 9:30 pm, lamps barely change it | r85_body_combo_hv_lamps.png | — |
| Fishing p67 pools, aim v4, finds v3b | fishing | **APPROVED (r85)** | r85_fishing_render.png | — |
| P64 re-shots | content | **APPROVED, closed (r85)** | r85_p64_after.png | forage grass patch |
| Render Low preset | rendering | **APPROVED (r85)** | r85_fishing_render.png | need High/Ultra + night |
| Cloak redesign + Brann beard + sturdy sleeves | wardrobe | **cloak: HIDE for v0.3 unless shoulder points + front opening fixed (r86)**; beard + sleeves APPROVED | r86_wardrobe_r84_cloak_beard_sleeves.png | front reads as vest with spiky shoulders |
| P75 waterfall | world | **REJECTED (r86)**: purple scale mound, floating shelf rock | r86_env_v2_12_fp_falls.png | rebuild with cliff kit v4 + embedding rules |
| Elder trunk bark | lookdev | cobble bug FIXED; bark style REJECTED (black ink lines, floating fungi) | r86_env_v2_11_fp_elder_trunk.png | — |
| Village Square v35 build | world (village square lead) | **layout APPROVED (r87); 5 must-fix before ship**: no villagers/life, hearth = orange cone, blossom crown floats, bare foreground cobble, south spawn camera blocked by pole + blank boards | r87_village_v35_before_after_13.jpg, r87_village_v35_after_bakery_21_5.jpg | lighting day/dusk/night excellent |
| Hooded cloak (r86 front) | wardrobe | **STAY HIDDEN (r88)**: still reads as a vest from the front | r88_wardrobe_r86_cloak_front.png | drape over upper arm; front to knee |
| env_v2_13 (blossom, elder, hearth guard, border bed) | lookdev | elder trunk + far, hearth guard, border bed APPROVED; **blossom crown REJECTED (spike branches, floating puffs)** | r88_env_v2_13_contact.png | — |
| Lantern Dice re-shoot | interiors | **APPROVED, owner-showable (r88)** | r88_dice_contact.png | — |
| P65 ground frames | content | REJECTED as evidence (purple mound, floating rock) | r88_p65_contact.png | re-shoot at cliff kit v4 cliff |
| Housing showcases v1 | housing | APPROVED with fixes (empty tanks, faceted rocks/flowers) | r88_housing_showcases_v1.png | — |
| Fishing keepsakes v1 | fishing | designs APPROVED; finish REJECTED (flat primitives) | r88_fishing_keepsakes_v1.png | — |
| Emote rework r85 (19 clips, 720 px) | emotes | **APPROVED for v0.3 (r89)**: 15 approved, 4 near (peace, point, bow, dance) | r89_emotes_r85_strips_0.png … _4.png | close-up crops raised hands |
| Hooded cloak r88 | wardrobe | **design APPROVED (r90)**; ship only if shoulder/chest holes fixed | r90_wardrobe_r88_cloak.png | front panels too dark |
| Kilt r88 (motion) | wardrobe | **REJECTED in motion (r90)**: hem tears, thigh through, sock gap | r90_wardrobe_r88_kilt.png | — |
| Blossom fork fix v2.14 | lookdev | **APPROVED for v0.3 (r90)**: no floating puffs at gameplay distance | r90_env_v2_14_blossom_contact.png | close-up spikes, ink bark |
| Housing P71 night lamps | housing | **APPROVED (r90)** | r90_hv24_night_contact.png | outside windows dark, bright night sky, glowing mirror |
| Emotes 21174870 fixes, props 4dd46b18, world 88968656/edc1df4c, square 69d2eacb | various | NOT REVIEWED: no new images in team/review | — | — |
| Emotes r89 fixes | emotes | **8/9 APPROVED (r91)**; Point near (hair hides face, hand off-frame) | r91_emotes_r89_strips_0.png | with Point, all 19 approved |
| Housing showcases v2 | housing | **APPROVED, owner-showable (r91)** | r91_housing_showcases_v2.png | terrarium flowers, dull fish |
| Fishing keepsakes v2 | fishing | 5/7 APPROVED; sailboat + spectacles REJECTED (brick texture) | r91_fishing_keepsakes_v2.png | — |
| Emote Peace + Heart | emotes | **APPROVALS WITHDRAWN (r92)**: peace shows back of hand (UK V-sign insult); heart forms no heart | r92_emote_peace_hold.png, r92_emote_heart_hold.png | owner caught both |
| Village Square r87 re-shoot | world (village square) | **3/5 must-fixes done (r92)**: hearth fire, blossom, south arrival fixed; **still no villagers/life**; foreground partly | r92_village_r87_bakery_18_8.jpg, r92_village_r87_south_21_5.jpg | dirt disc in south view; night smoke ribbon |
| Cloak + kilt motion r90 | wardrobe | **both STAY HIDDEN (r92)**: cloak balloons at hips + slivers + trousers through; kilt splits into two legs on sturdy | r92_wardrobe_r90_motion.png | — |
| Waterfall v2, north cliff, cliff colours | world/lookdev | NOT POSTED | — | — |
| North cliff v2 | world | **REJECTED (r93)**: flat wall with stuck-on stones | r93_world_r84_north_cliff_30m_v2.png | build face from cliff kit columns |
| P78 pier access | world | **APPROVED (r93)**, owner-showable | r93_world_p78_pier_access.png | hut round window blob; plain hut |
| Props r91 fixes, starfall arch | art | sailboat, spectacles, terrarium, tank APPROVED; starfall columns REJECTED (grey bollards) | r93_props_r91_fixes.png | — |
| Night sky dim | render | **APPROVED (r93)** | r93_render_night_sky_before_after.png | — |
| Cloak 8e7a3686 | wardrobe | **STAY HIDDEN for v0.3 (r93)**; recommend stopping iteration | r93_wardrobe_r90_motion.png | — |
| Housing night polish 60562aa6 | housing | NOT POSTED | — | — |
| Village life (r92 frames) | world (square) | life present only in compat frames; **Forward+ set still empty (r94)** | r94_village_r92_life_gl_bakery_13.jpg | origami plant; night smoke ribbon persists |
| In-world cliff faces 7074894a | world | **REJECTED (r94)**: flat wall + stuck-on stones; push kit columns out 0.8–1.5 m | r94_lookdev_props_contact.png | — |
| Emotes r92 hand fixes | emotes | **peace + point APPROVED**; heart near; heart_m REJECTED (arm over face) | r94_emote_peace_hold.png | — |
| Core locomotion anim r1 | animation polish | **APPROVED for v0.3 (r94)** | r94_anim_r1_a.png | arm swing too small |
| Cliff colour, kit piece, blossom bark, starfall stones | lookdev/art | **APPROVED (r94)** | r94_lookdev_props_contact.png | — |
| Plaza night render | rendering | sky APPROVED; **warm lights lost (REJECTED)** | r94_render_plaza_night_before_after.png | festoons gone, lamps dim |
| Wardrobe motion sweep | wardrobe | run/jump APPROVED; **floor sit with skirts REJECTED (blocking)** | r94_wardrobe_motion_slim.png | — |
| North cliff kit face r93 | world | **NOT APPROVED (r95)**: reads as masonry wall (level courses, straight top, flat shelf) | r95_world_r93_north_cliff_kit_face.png | vertical varied columns, curve, sloped ledges |
| Waterfall kit face r93 | world | near (r95): ghosted tree in front hides the fall | r95_world_r93_waterfall_kit_face.png | — |
| Hut steps + rail | world | **APPROVED (r95)** | r95_world_r93_hut_steps_rail.png | round window blob |
| Village life (GL) all times | world (square) | **life APPROVED in GL (r95)**; Forward+ life frame still missing | r95_village_life_gl_east_13.jpg | floating flame icon by hearth |
| Heart hands refit (ed519761), skirt floor-sit (59f3136e) | emotes / wardrobe | NOT POSTED | — | — |
| South arrival + hearth fire v2.16 | lookdev | **APPROVED, owner-showable (r96)** | r96_env_v2_16_fp_south_13.png, r96_env_v2_16_fp_south_21_5.png | path-edge smear |
| Night warmth (GL) | render | direction APPROVED (r96); Forward+ festoon frame wanted | r96_lookdev_render_contact.png | — |
| Heart emote r95 | emotes | **REJECTED (r96)**: clasped hands, no heart shape | r96_emote_heart_hold.png | follow refs |
| Skirt floor sit r94 | wardrobe | **REJECTED (r96)**: tray + tears; use side-saddle sit or block floor sit for skirts | r96_wardrobe_r94_skirt_sit.png | — |
| Interaction anim r2 | animation polish | **APPROVED (r96)** except bench sit (no bench in shot) | r96_anim_r2_0.png | — |
| Side-saddle sit (skirts) | animation / wardrobe | **APPROVED as v0.3 skirt sit (r97)**, pending drape bake | r97_anim_side_sit_apron_dress.png | — |
| Bench sit/stand r3 | animation | **APPROVED (r97)** | r97_anim_bench_sit_stand.png | seat marker offset (Village) |
| Lamp post footing | world/lookdev | approved with fix (r97): orange lump base | r97_lamp_post_footing_fix.png | stone plinth or iron flange |
| Map screen v16 | systems/UI | **UI APPROVED (r97)**; KK grid label bug, re-shoot 26×26 | r97_systems_map_grid_v16.jpg | use letter+number (K11) |
| Skirt knees-up sit v2 | wardrobe | **REJECTED (r97)**; stop: route skirts to side-saddle sit | r97_wardrobe_r94_skirt_sit_v2.png | — |
| Side-saddle sit re-shoot | animation | NOT REVIEWABLE (r98): clips predate 3b3da830/4e8c5408 | — | re-render requested |
| Heart emote (r96 frames) | emotes | **heart APPROVED (r98)**, first real heart; **heart_m REJECTED** (hands apart, no outline) | r98_emote_heart_zoom.png | raise/square the heart; re-check heart_m after a2db6be5 |
| North cliff broken r95 | world | **NEAR (r99)**: silhouette fixed; still stacked bread-loaf blocks | r99_world_r95_north_cliff_broken.png | bigger slabs, vertical cracks; fir bark ink lines |
| Map 26×26 + quest card HUD | systems/UI | **APPROVED (r99)** | r99_systems_map_grid_v16.jpg, r99_systems_hud_quest_card_r97.jpg | world: floating diamond, dry fountain |
| First-time village walkthrough sign-off | AD gate | QA v3 clean incl. bakery (r100); **still need Forward+ walkthrough capture day + night with life + HUD** | — | see producer.md r99 |
| Lamp base iron flange | content/world | **APPROVED (r100)** | r100_roadmouth_south_close_13.png | path smear, blank board, plain plaster remain |
| Quest waypoint beacon r99 | systems | **APPROVED with fix (r101)**: grounded gold lantern; light shaft too tall/bright | r101_quest_beacon_day.jpg, r101_quest_beacon_night.jpg | fade beam by 6–8 m, soften ring |
| Fishing hut v2.17 (windows, net, sign) | lookdev/world | **APPROVED (r101)** | r101_fishing_hut_side.png | glass tint; roof green; want in-world lake shot |
| Lime-wash plaster v2.17 | lookdev | **APPROVED with fix (r102)**: bakery lavender owner-showable | env_v2_17_fp_plaster_bakery_13.png, env_v2_17_fp_plaster_florist_13.png | pale sage reads grey-blue damp-stained: halve wash on pale plasters, warm-violet dark side, dirt band at base |
| Road-mouth orange smear | lookdev | **APPROVED with small fix (r102)** | env_v2_17_fp_road_mouth_13.png | faint ochre strip bottom-left corner; check all 5 road mouths |
| Lamp base: stepped plinth + flange | lookdev | **REJECTED as replacement (r102); r100 iron flange stays** | img/r102_lamp_flange_vs_plinth.png | in place reads as peach loaf/lump; dither moss on steps; any future plinth = cool village stone, crisp bevels, in-place frame |
| North cliff from mill path (r99) | world | **NOT APPROVED (r102)**: frame predates the 1b896ace sheer slabs; mid/right still coursed blocks under a level top | world_r99_north_cliff_path.png | boulder hides player; pale ghosted coil/arch on crest; ladder-like rungs on face; re-render from main |
| Observatory stair, deck views, overlook (1b896ace, 07418b7b) | world | PENDING (r102): no frames in team/review | — | — |
| Heart (feminine) upper-chest polish (35b50e3b, 6928dbc3) | emotes | PENDING (r102): no frame newer than r96 | — | r98 shape approval stands |
| Heart_m (emotes/r98, after a2db6be5) | emotes | **APPROVED with fix (r102)**: lobes, thumbs at the point, open centre, face clear | img/r102_emote_heart_m_hands.png | owner rule: fingertips must touch at the top (~2 cm gap now); soften locked elbows |
| First-time village walkthrough sign-off | AD gate | **BLOCKED (r102)**: no capture in team/review/walkthrough/ | — | needs Forward+ 13:00 + 21:30 path with villagers, dog, birds, HUD |
| Quest beacon beam softened (e2d18b97) | systems | **APPROVED (r103)**: beam fix done day + night (GL) | systems_quest_beacon_r99_day.jpg, systems_quest_beacon_r99_night.jpg | NEW must-fix: beacon stem through a villager (day), keep ≥0.8 m off NPC markers; white untextured pillars west of tower (Village/Props) |
| Lamp post iron flange via generator (0b60ee52) | lookdev | PENDING (r103): no frame | — | need in-place road-mouth Forward+ frame from main |
| North cliff re-frame, POI ghost fix, deeper top (5fff1abc, 446a6425) | world | PENDING (r103): no frames after 1b896ace/446a6425 | — | need cliff path + meadow re-renders, crest skyline solid, observatory stair/deck, overlook; post world_poi_check [face] output for the rungs |
