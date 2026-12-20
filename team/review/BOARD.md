# Art review board (Art Director) — bar: team/STYLE_GUIDE.md
Status: REJECTED → IN PROGRESS → APPROVED. Images in team/review/img/ (r0 = before overhaul).

| asset group | owner | status | latest review image | notes |
|---|---|---|---|---|
| Shaders (toon/building/foliage/stone) | lookdev | REJECTED | r0_env_buildings.png | clay: no maps, pastel wash, white haze; needs PBR maps + spec + AO |
| Texture library | materials | **APPROVED** (except 5 small fixes) | r9_materials_2b..6b.png | softness pass matches the board; fix foundation/flagstone moss, maple/elder bark, metal blotches, painted-plank stains, forest_floor |
| Buildings — bakery (HERO) | lookdev | **APPROVED** | r12_env_v2_2_bakery_cycles.png | Godot re-verify in plaza shot |
| Buildings — cottage_rose (HERO) | lookdev | IN PROGRESS (near) | r9_cottage_v2_2.png | sage now; too much green, sharp tile tips, needs wobble |
| Buildings — rollout (21) | lookdev | IN PROGRESS (geometry approved) | r12_env_v2_2_rollout_cycles.png | desaturate roofs, warm stone, greenhouse glass |
| Trees (HERO: oak) | lookdev | **APPROVED for playtest in Godot (with fixes)**; willow REJECTED (near) | r28_env_v2_3_alltrees_godot.png, r28_env_v2_3_oak_godot.png | fix: black core spheres showing, flat one-tone canopy (needs 3 tones), busy leaf texture; willow strands = rosette garlands; fir still missing |
| Rocks/ore | lookdev | REJECTED | r0_env_rocks.png | untextured |
| Decor | lookdev | IN PROGRESS | r6_env_v2_1_plaza_decor_cycles.png | APPROVED: lamp_globe, topiary x3, iron_railing, raised_bed, urn_planter. Fountain: water shader needed. Rest of decor: retexture |
| Starter house + rooms | housing | IN PROGRESS | r7_housing_v2_2.png, _3, _5, _6 | exterior textured (good); plaster blotches, choppy floor, bare interiors, flat big thatch roof |
| Props: axe, pickaxe, chest, fence_gate, workbench, sign, lamp_post, scarecrow, logs, pie, potato, plank, ladybug | art | **APPROVED** | r4_art_v2_1.png, r4_art_v2_2.png | textured, planks/bands/nails |
| Props: watering_can, bug_net, fishing_rod, crops, fish, bars, butterfly, soil | art | IN PROGRESS | r4_art_v2_*.png | faceted / unfinished, fix list sent |
| Characters — player (HERO) | charart | IN PROGRESS (v2) | r4_charart_lineup_v2.png | proportions APPROVED (6.2–6.5 heads); faces semi-real, helmet hair, broken trim bands, floating collars |
| Characters — faces v3 (owner rejected v2) | charart | REJECTED (round 4) | r10_charart_faces_v3_4.png | hair direction now right; eyes (no lid/lash kit), neutral mouth, helmet top, box brows remain |
| Wildlife | wildlife | IN PROGRESS | r1_wildlife.png | shapes pass; needs fur/feather texture |
| World: lake shore (HERO), plaza, terrain | world | REJECTED (round 15, real progress) | r15_world_v2_1..7.png | keep: cobble, water colour, night glow. Fix: KayKit cone pines + faceted bushes, sparse grass, fog-band sky, scale-tiled cliffs, empty plaza, placeholders in frame |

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
| Eye/face kit (TOP PRIORITY) | eye&face specialist | Round 5: checklist 10/10 (Cycles); D1–D7: D3, D4, D5-adult pass; D1, D6 near; D2, D7 open. NOT final | r29_eyekit_5_bust.png, r30_eyekit_5.png (base r26_eyekit_4_bust.png) | next: lids 25–33 %, graphic liner band + wing, deeper iris, lid crease/tone, firmer nose tip, cheekbone, contour; hairless trio + Godot 3 m / 8 m required |
| Hair sway (long curls) | hairkit | APPROVED (playtest) | hairkit_4_sway_long_curls.gif | extend to long waves, braids, bun strands, straight |
| Furniture set v4 | housing | **5/6 APPROVED** | r20_housing_v4_furniture_sheet.png | approved: dresser, table, chair, lamp(tweak), bed(tweak: quilt thickness, pillow). Armchair near: piping, weave, patterned cushion |
| Starter interior v3 | housing | REJECTED (round 15) | r15_housing_v3_starter_interior.png | shell good; chibi placeholder in shot, plastic KayKit furniture, thin clutter, flat light |
| Interior decor sheet v3 | housing | PARTLY APPROVED | r15_housing_v3_decor_sheet.png | approved: shelf, herbs, frames, rug(tweak). Rejected: pixel paintings, clay hydrangea leaves |
| Props: gems, ore, bars, tomato/strawberry (soft pass) | art | IN PROGRESS (round 21) | r21_art_v3_1_soft_props.png | approved: cut gems(tweak), ores, tomato, jade. Rejected: bars (regressed to smooth plastic), crystal clusters, starheart, strawberry |
| Face customisation layer + creator UI | facecustom | UI APPROVED; layer ~70 % approved (round 25); awaiting new head | r25_facecustom_r2_1..5 | open: smoky, outer V, deep-tone mask, lashes, brow hatch, preview camera. (r19 notes:) | fix: blown-out preview, faint eyeshadow, ragged lips, blush band, thin brows, deep-tone mask/sheen, comb lashes. Two-tone hair, liner, freckles approved |
| Hair material in Godot | hairkit+lookdev | REJECTED in-engine | r19_facecustom_1_presets.png | edge streaks, bald hairline patch, no sheen (Cycles approvals stand) |
| Starter interior v4 (furnished, eye height) | housing | IN PROGRESS (near) | r23_housing_v4_starter_interior_2.png | cozy and chunky; fix: no ceiling, one-orange wood everywhere, hot saturation/blown windows, armchair moiré, floor gaps, pixel paintings |
| Hair sway in Godot (long curls) | hairkit | **APPROVED in-engine** | r31_hairkit_7_sway_ingame_long_curls.png | cap back-swing, face collision; hair material reads matte here (good) |
| Player outfit in Godot (dress + apron) | charart/player | REJECTED in-engine | r31_hairkit_7_sway_ingame_long_curls.png | leg clips through skirt, jagged apron/collar edges, flat fabric, stiff arms |
| Hair sway in Godot (braided pigtails) | hairkit | APPROVED in-engine (2 fixes) | r32_hairkit_7_sway_ingame_braids.png | last-joint hook kink; braid crosses the face on sharp turns |
