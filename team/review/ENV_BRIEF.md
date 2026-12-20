# Hearthvale Environment Brief (P19–P22, P14, P15, P18) — scale, terrain, grass, density

Author: Environment Design researcher / scale auditor, 20 Dec. Status: **proposal for the Art Director to adopt as binding**.
Inputs: owner playtest v0.1 (team/PLAYTEST_FEEDBACK_v0.1.md), STYLE_GUIDE §0, owner refs `team/review/references/ref_01..05`
(mood only), shots `team/review/world_v2_1..3.png`, a measured audit of every environment/housing GLB
(`tools/envaudit/scale_audit.py`, raw tables in `team/review/ENV_AUDIT_RAW.md`), the placement code in `src/world`,
`src/gameplay/stations.gd`, `src/social/social_world.gd`, `src/farm/build_catalogue.gd`, and public articles (sources at the end).
Not done: the engine was not run. All sizes are measured from the files and the code, not from a running build.
Player reference everywhere: **P = 1.86 m** (slim build). Eye height about 1.72 m.

---
## 0. The one-paragraph answer
The Lookdev village buildings are **not small in metres** (cottages 8.5–9.5 m tall with 3.0 m doors, shops 10–15 m, windmill
16.8 m). They *read* as character-height for four measurable reasons: (1) the default camera sits **4.3 m up**, level with or above
every single-storey eaves line (3.2–4.7 m), so the player looks *across* roofs instead of *up* at them; (2) the buildings stand
**20–40 m away** across a 34 m empty disc, where a 9 m cottage covers 14–27 % of the frame while the player covers 23 %;
(3) everything the player actually walks up to and uses is a **genuinely tiny placeholder**: a 3.2 m tent as the wardrobe, a 4.9 m
"market building", trading booths **1.69 m tall**, a 1.72 m Great Hearth; (4) most buildings have **one storey and 3–7 big features**,
and trees were no taller than the roofs, so nothing gives a storey count or towers over the street. Do **not** scale the ring
buildings up uniformly. Fix the camera, the distances, the stations and the storeys. Numbers below.

---
## 1. Diagnosis: why it reads as a school project

### 1.1 Scale (P19, P14)
| cause | evidence | effect |
|---|---|---|
| Camera above the eaves | `player_camera.gd`: zoom 7.5 m, pitch −18°, pivot ≈1.98 m → camera height **4.3 m**. Eaves: cottages 3.8–4.2 m, smithy 3.2 m, tavern porch 3.7 m | Roof edges sit on the horizon line. Anything at or below the eye line reads as "my size". world_v2_2 is shot the same way: every building is below the horizon band |
| Buildings far away | Ring centres at 30–35 m, plaza paving radius 17 m, spawn at (0,0,10). From the default camera the bakery ridge (8.6 m at 28.6 m) is **27 %** of frame height, cottage_thatch **14 %**; the player is **23 %** | On screen the player is as tall as the houses. At 10 m the same cottage would be 59 % |
| No enclosure | Open width across the plaza and lawn ≈ 55–60 m against 9–12 m facades = about 6:1 | Reads as houses around a field (world_v2_1), not a square you walk into |
| Tiny things at the player's feet | wardrobe tent 3.23 m; KayKit market ×5 = 4.91 m whole "building"; trading booths (market_stall squeezed to 2.6 m wide) **1.69 m**; hearth_shrine 1.72 m; cooking = a 1.32 m stove in the open | These are the objects he stood next to. The "gazebo" in P14 is the KayKit tent |
| Few, large features | Cottage facade ≈ 8 m: 1 door (3.0 × 1.6 m), 2 windows (1.0–1.4 m), one storey. Fences 1.27–1.43 m (chest high), cottage doors 1.6× P | Feature count is how the eye counts storeys. Few big features = small toy building; oversized doors and fences make the *character* look child-sized |
| Nothing taller than the roofs | Tree files 7.7–11 m (now ×1.25–1.4 in the v0.2 working tree, good); one tower (library 12 m), windmill off to the side | Flat skyline, no landmark hierarchy |
| Leftover KayKit miniatures | farm buildables: windmill ×7 = 10.2 m (village one is 16.8), tent 3.6 m, barrel/crate ×6 = 1.27 m cubes; menu backdrop | Two scale systems in one world |

### 1.2 Sparseness and composition (P22, P15, P8)
- world_v2_2: the frame is 55 % bare cobble. Props sit as single items spaced evenly (bench, bed, bench), not in groups. No
  foreground, no overlap between layers: ground plane → row of houses → row of hills, three flat bands.
- world_v2_1: buildings are scattered at equal gaps (≈8.5 m) on a circle. No street, no corner, no alley, no "round the bend"
  reveal. Every facade is fully visible from everywhere, so there is nothing to discover.
- Lawns between buildings are empty apart from uniform tufts. No gardens, fences, washing lines, wood stores, paths to doors.
- Dressing per building is 0–3 random props beside the wall (`_props_beside`), not a designed frontage.

### 1.3 Terrain (P20)
- The village is a perfectly flat disc of radius 44 m at y = 0 (`TerrainGen.VILLAGE_FLAT`); plots and paths are flat too.
  Flat ground + high camera = the "model on a table" look.
- Hills are smooth noise lumps with no structure: no terraces, ledges, cliffs with real rock meshes, or outcrops (world_v2_3:
  the slope texture is stretched over heightfield triangles; AD round 15 point 5).
- Paths are constant-width ribbons with straight runs (west path: 50 m nearly straight) and a hard texture edge.
- Layer masks are per-vertex on a 1 m grid, so every material edge is a 1 m zig-zag or a blur.
- Shoreline is a clean sand ring of constant width (world_v2_3) with a hard grass edge.

### 1.4 Grass and ground cover (P21)
- Density: one 16-blade tuft per ≈0.95 m cell at ~62 % fill = about **0.7 tufts/m², ≈11 blades/m²** (`world_scenery.gd` ~1070).
  ref_01/03/05 show continuous cover where the ground is never visible near the camera: roughly 10× what we have.
- Each tuft is a separate star-shaped spike with visible ground between (world_v2_3 foreground, world_v2_1 lawn). The jittered
  grid still shows rows.
- Blade colour and ground colour differ, so every tuft reads as an object on a carpet. No clumping in height, no wind waves
  across the field, no flowers except lupin drifts, no clover, leaves, pebbles or ferns.

### 1.5 Repetition
- Ten buildings at equal spacing facing the same point; lamp posts on an even ring at r = 22 m; benches on an even ring at 6.8 m.
- Forest = one fir silhouette at near-uniform spacing and size (world_v2_3). No groves, clearings, undergrowth or size variety.
- One cobble texture across the whole plaza apart from the ring pattern.

### 1.6 What already works (keep)
Lighting, lavender shadows, sky colour, smoke (owner said so). Lookdev building finish (owner 17:00: "buildings look good").
Leaf-card trees (round 28). Fountain ×1.45 = 9.0 m wide, 5.9 m tall at the centre (v0.2). Lake colour by depth, lupin drifts.

---
## 2. SCALE METRICS — binding numbers for P = 1.86 m, third-person camera
Rule of thumb used below: **things the body touches are real size (seats, tables, steps, rails); openings and architecture are
1.3–1.5× real; landmarks and scenery trees are bigger still.** Third-person games oversize doors and rooms because true-scale
spaces look tiny through a camera that floats behind the character and because the camera and collision capsule need clearance
(GamesRadar developer round-up; World of Level Design gives true-scale starting points of a 1.8 m character, 2.1–2.3 m doors,
3–4 m walls). Disney parks do the reverse upstairs: full-size ground floors with smaller upper floors so facades look taller
without towering (forced perspective). We use both.

### 2.1 Camera (the cheapest scale fix; for the Movement/Player specialist)
| setting | now | target |
|---|---|---|
| default distance | 7.5 m | **5.0–6.0 m** outdoors (keep 14 m max zoom) |
| default pitch | −18° | **−8° to −10°** (camera height ≈ 2.8–3.0 m, below every eaves line) |
| pivot | head + 0.12 | keep; shoulder offset 0.45 m keep |
| FOV | 62° vertical | 55–60° |
Test: standing 6 m in front of any cottage door with the default camera, the eaves must be **above** the horizon line and the ridge
must leave the top third of the frame only when the player backs off beyond 12 m.

### 2.2 Architecture
| element | cottage (1 or 1½ storey) | shop (2 storey) | landmark (tavern, hall, library, mill) |
|---|---|---|---|
| door leaf h × w | **2.5–2.6 × 1.3–1.4 m** (1.35–1.4 P) | 2.7–2.9 × 1.5–1.6, or double 2.2–2.4 wide | 3.0–3.4 × 1.8–2.4 |
| clear walk-through (collision) | ≥ 2.3 × 1.2 m | ≥ 2.4 × 1.4 | ≥ 2.8 × 1.8 |
| ground-floor height (floor to floor) | 3.4–3.6 m | 3.6–3.8 m | 4.0–4.5 m |
| upper floor height | attic/dormer 2.4–2.8 | 2.8–3.0 (≈0.8 of ground floor) | 3.0–3.4 |
| eaves | **3.2–3.8 m** (1½ storey 4.5–5.0) | **6.4–7.2 m** | main 7–9 m; porches 3.2–3.6 |
| ridge | **6.5–8.0 m** | **10–12 m** | 13–16 m; towers, cupolas, mill cap **16–22 m** |
| footprint | 7–9 × 6–8 m | 8–10 × 8–10 m | 12–16 m long |
| stone plinth / foundation | 0.3–0.6 m (absorbs slope) | 0.4–0.9 m | 0.6–1.2 m with steps |
| roof | pitch 45–55°, overhang 0.5–0.8 m, edge thickness 0.15–0.25 m | same | same, plus a unique top |
| chimney above ridge | 0.8–1.5 m | 1.0–1.8 m | 1.5–2.5 m |
- **Windows, ground floor:** sill **0.9–1.1 m** (the player can look in), opening 1.3–1.5 m tall × 0.9–1.1 m wide, head aligned
  with the door head (≈2.5 m). Shop/bay windows: sill 0.6–0.8 m, 1.8–2.4 m wide × 1.6–1.8 m. Upper-floor windows 0.85× the
  ground-floor size. Panes 0.35–0.45 m.
- **Feature count (the storey cue):** a plaza facade needs ≥ 2 window rows or 1 row + dormers, ≥ 5 openings on a 9 m front, a string
  course or jetty at the floor line, and something at the top (dormer, cupola, sign, weathervane).
- **Steps:** rise 0.18–0.20 m, tread 0.35–0.40 m, width ≥ 1.6 m. Ramps ≤ 20°.
- **Interiors (housing kit):** ceiling 3.4–3.8 m, door leaf 2.5–2.7 × 1.2–1.3 m.

### 2.3 Street furniture and props
| item | binding size |
|---|---|
| garden / picket fence | 0.95–1.05 m; field rail fence 1.1–1.2 m; gate matches fence +0.1 m |
| iron railing | 1.05–1.15 m; posts with finials to 1.3 m |
| low wall (sit-on) / retaining wall | 0.45–0.55 m / 0.9–2.0 m |
| hedge / topiary | 1.0–1.3 m / 1.8–2.7 m |
| bench | seat 0.48–0.52 m, back 0.95–1.0 m, length 1.8–2.2 m |
| table / cafe table / counter, workbench, stall counter | 0.78–0.85 m / 0.75 m / 0.95–1.0 m |
| stool / chair seat | 0.45–0.50 m |
| market stall | footprint 3.0–3.6 × 2.0–2.4 m; awning lowest edge **≥ 2.3 m**; awning top 3.0–3.6 m; a stall is always taller than P × 1.6 |
| pavilion / gazebo / changing booth | floor Ø 4.5–6 m, eaves 2.8–3.2 m, top **5–6.5 m** |
| street lamp post | **4.0–4.6 m**, light at 3.6–4.0 m, spacing 10–14 m on main routes only |
| path lantern post / wall lantern | 2.4–2.8 m / fixed at 2.4–2.6 m |
| well | wall 0.9–1.0 m, roof top 3.6–4.0 m, Ø 2.4–3.0 m |
| barrel / crate / sack | 0.95–1.05 m / 0.6–0.9 m / 0.45–0.6 m |
| mailbox / bollard | 1.2–1.3 m / 0.8–0.9 m |
| notice board | 2.6–3.2 m tall, 2.4–3.2 m wide, board centre at 1.5–1.6 m |
| village gate arch | clear opening 4.0–4.5 m high × 5–6 m wide |
| bridge | deck 3.0–3.5 m wide, rail 1.0–1.1 m |
| **fountain (plaza centre)** | basin Ø **7–9 m**, rim 0.5 m (sit-on), top **5–6.5 m**, ≈ ⅓ of the paved diameter |
| **Great Hearth** | Ø 4–5 m, 3–3.5 m to the top of the lantern posts (it names the game) |

### 2.4 Ground plan
| item | binding size |
|---|---|
| footpath to a door / wild trail | 1.6–2.0 m / 2.0–2.5 m |
| main road | 4–5 m (now 3.8 m: fine) |
| village street, facade to facade | **6–9 m** (height : width between 1:1 and 1:1.5) |
| alley / gap between neighbours | 1.5–3.5 m, or joined walls. No 8 m lawns between plaza buildings |
| plaza paving | **Ø 22–26 m** (now 34 m) |
| plaza, facade to facade | **30–36 m** (now ≈ 55–60 m); facades 3–5 m behind the paving edge |
| open "event" area kept clear | one 8 × 8 m quadrant |
| straight path run without a bend, dip or object | ≤ 40 m |

### 2.5 Trees and rocks (scenery trees are much taller than cottages)
| species | file now | target in world | how |
|---|---|---|---|
| blossom / ornamental (plaza, gardens) | 7.7 m | 6.5–8 m | keep |
| birch | 9.0 m | 11–13 m | ×1.3 |
| oak | 10.5 m, Ø 10 m | 14–17 m, canopy Ø 12–16 m | ×1.4–1.5 |
| maple | 10.4 m | 13–15 m | ×1.3–1.4 |
| willow | 8.5 m | 11–13 m | ×1.4 |
| starwood | 11.3 m | 13–15 m | ×1.25 |
| elder (landmark) | 17.4 m | **24–28 m** | ×1.5 or rebuild |
| scenery broadleaf a/b/c, autumn | 9.2–11.1 m | **14–20 m** (1.5–2.5× a cottage ridge) | code already ×1.4 × 0.85–1.25; raise the floor to ×1.5 |
| fir / scenery fir | 8.2 / 7.9 m | **16–24 m, 5–7 m wide** | rebuild taller and narrower; uniform ×2 gives fat firs |
Leaf size is a scale cue: when a tree is scaled above ×1.4, regenerate it with more cards rather than bigger ones (leaf cards
stay 0.25–0.45 m). Trunk at breast height: 0.35–0.6 m for 12 m trees, 0.8–1.4 m for 18 m+, with root flare ×1.8.
Bushes 0.8–1.6 m. Boulders in mixed sizes 0.5 / 1.5 / 3–4 m (never one size). Cliff faces 6–25 m built from rock meshes.

### 2.6 Signs (see §7)
Hanging shop sign: board 1.0–1.3 m wide × 0.8–1.0 m, bottom edge 2.6–3.0 m, icon ≥ 0.6 m. Station post sign: 2.3–2.6 m tall,
board 0.9 × 0.7 m centred at 2.0 m, icon ≥ 0.5 m. Fingerpost 2.8–3.2 m, arms 0.9–1.1 m. Readability test: icon recognisable at 30 m.

---
## 3. Audit (Part B): actual vs target
Method: `python3 tools/envaudit/scale_audit.py` reads each GLB, applies node transforms and measures per material: roof
materials → eaves (lowest roof vertex; can be a porch or dormer roof) and ridge; `door_*` pieces → leaf size; `window_glow` /
glass pieces → sill and size. Village code instances Lookdev buildings at scale 1 (`world_village._building`), import
root_scale 1. Full tables for 175 files plus 20 as-placed entries: `team/review/ENV_AUDIT_RAW.md`. Limits: KayKit files have one atlas material, so
their doors and windows could not be measured; bounding heights include chimneys and finials.

### 3.1 Village buildings (placed at scale 1)
| asset | total H | eaves | ridge | door leaf | lowest sill | target class | verdict → action |
|---|---|---|---|---|---|---|---|
| cottage_rose | 9.54 | 4.22 | 7.77 | 2.98 × 1.61 | 1.35 | cottage | size OK. Door → 2.6 × 1.4, sills → 1.0 |
| cottage_stone | 8.79 | 4.02 | 7.37 | 2.98 × 1.59 | 1.30 | cottage | same |
| cottage_thatch | 8.48 | 3.78 | 7.40 | 2.98 × 1.58 | **1.55** | cottage | same; sill 0.55 m too high |
| cottage_round | 9.25 | 4.14 | 8.26 | 2.98 × 1.58 | **1.70** | cottage | same; sill 0.7 m too high |
| cottage_tall | 12.47 | 7.32 | 10.97 | 2.98 × 1.62 | 1.30 | 2 storey | OK (only used as the forest cabin: bring one into the village) |
| tailor | 12.67 | 7.52 | 11.57 | 2.98 × 1.51 | 1.15 | shop | OK. Host the wardrobe here |
| bakery | 10.51 | 4.52 | 8.57 | 2.98 × 1.61 | 1.15 | shop | **1 storey: add an upper floor** (+2.9 m → eaves ≈ 7.4, ridge ≈ 11.4) |
| florist | 8.87 | 4.22 | 7.57 | 2.98 × 1.60 | 0.42 (shop window) | shop | **add an upper floor** or a tall dormer gable (eaves ≥ 6.4) |
| blacksmith | 10.47 | 3.21 | 7.77 | 2.98 × 1.89 | 1.40 | workshop | 1 storey is right for a forge; raise the chimney stack to 12–13 m, sills → 1.0 |
| carpenter | 8.62 | 4.73 | 8.57 | 2 × (3.00 × 1.51) | 1.40 | barn | OK; add a loft door + hoist beam for a second row of features |
| general_store | 15.80 | 7.92 | 15.10 | (arcade) | 5.10 (upper) | landmark | OK. Host the market station in its arcade |
| tavern | 14.27 | 3.74 (porch) | 12.37 | 3.18 × 1.98 | 1.30 | landmark | OK |
| library + tower | 12.08 | 4.91 | 11.25 | 3.18 × 1.81 | 1.40 | landmark | hall OK; **tower +5–6 m** (to 17–18 m) so it is a skyline landmark |
| windmill | 16.79 | 10.19 | 14.25 | 2.98 × 1.69 | 1.95 | landmark | OK; move it where it closes a street view. Optional ×1.15 (19 m) |
| fishing_hut | 9.81 (6.3 above floor) | 3.80 | 6.27 | 2.68 × 1.40 | 1.38 above floor | hut | OK |
| well | 3.92 | 2.65 | 3.70 | – | – | 3.6–4.0 | OK |
| market_stall | 4.20 (6.46 wide) | – | – | – | – | stall | file OK. **Never squeeze it to 2.6 m (see 3.2)** |
| notice_board | 3.32 | 2.56 | 3.20 | – | – | 2.6–3.2 | file OK; social scales it to 2.36–2.56 m: use ≥ ×0.9 |
| lamp_post | 3.57 | – | – | – | – | 4.0–4.6 | **×1.2** |
| wardrobe_booth | 4.90 (4.6 × 3.9) | – | – | – | – | 5–6.5 | file exists but **is not used**; ×1.15–1.25 or put it at the tailor |
| bridge | 15.8 long, 3 m deck | – | – | – | – | – | OK |
Summary: no ring building needs a uniform upscale. Cottage doors are 1.61 P (target 1.35–1.4), a leftover from the 2.4 m KayKit
knight the kit was built for; the generator takes `dh`/`dw` (`tools/envart/buildkit.py door(dw=1.6, dh=3.0)`), so this is a
parameter change plus a rebuild. Two shops need a second storey, one tower needs height.

### 3.2 What the player actually stands next to (as placed, with code scale) — the real offenders
| thing | code | size in world | vs P | target | action |
|---|---|---|---|---|---|
| **Trading Post booths** | `social_world.gd` `_model(market_stall, 2.6)` | 2.60 w × **1.69 m tall** | 0.91 | stall ≥ 3.0 m top, awning edge ≥ 2.3 | use the stall at **×0.8–1.0** (3.4–4.2 m); fewer, bigger booths |
| **Great Hearth** | `decor("hearth_shrine")` ×1 | Ø 2.82 × **1.72 m** | 0.92 | Ø 4–5 × 3–3.5 m | ×1.8 or rebuild as a landmark |
| **Wardrobe "gazebo"** (P14) | KayKit `tent.gltf` ×6.25 | 3.23 × 3.23 × **3.23 m**, no interior | 1.73 | pavilion top 5–6.5 m | delete the tent. Use `wardrobe_booth.glb` ×1.2 (5.9 m) under the tailor's awning |
| wardrobe mirror | box 1.0 × 2.0 m, no collider | 2.25 m top, walk-through | – | 2.3–2.5 m | modelled mirror + collider + reflection fake (Lookdev) |
| **Market station** | KayKit market ×5 | 9.0 × 6.6 × **4.91 m** miniature building | 2.62 | 2-storey read or a real stall | delete. Put the shop in the general_store arcade, or 2 real stalls |
| Cooking station | KayKit stove ×1.1 in the open | 1.32 m | 0.71 | counter 0.95–1.0 under a 3 m+ roof | outdoor kitchen lean-to at the tavern/bakery: brick oven, canopy 3.2–3.6 m |
| Workbench | farm `workbench.glb` ×1, alone | 2.0 × 1.8 m | 0.97 | under a roof | move into the carpenter's open front |
| Station signs (P18) | `sign.glb` ×1.4 + Label3D both sides | 2.26 m | 1.21 | §7 | replace (§7) |
| Lantern post | file 1.63 m (social scales to 2.8) | 1.63 | 0.88 | 2.4–2.8 | ×1.6 everywhere |
| Fences | fence 1.43, picket 1.27, gate 1.59, post 1.48 | chest high | 0.69–0.86 | 0.95–1.2 | **×0.78** (rail) / **×0.8** (picket), or rebuild |
| Iron railing | 1.35 | | 0.73 | 1.05–1.15 | ×0.82 |
| Stone bollard | 1.20 | | 0.65 | 0.8–0.9 | ×0.72 |
| Mailbox | 1.66 (social 1.25) | | 0.89 | 1.2–1.3 | ×0.75 everywhere |
| Ruin arch | 5.39 | | 2.9 | 7–9 (landmark) | ×1.5 |
| Farm buildable windmill | KayKit ×7 | **10.2 m** (village one 16.8) | | landmark | swap to the Lookdev windmill |
| Farm barrel / crate | KayKit ×6 | 1.27 m / 1.26 m cube | 0.68 | 1.0 / 0.6–0.9 | use Lookdev decor barrel/crate, or ×4.8 / ×4 |
| Farm tent | KayKit ×7 | 3.6 m | 1.94 | ok as a camping tent | restyle later |
| KayKit fallback homes (only if a GLB is missing) | ×7 | 6.5 m house, 9.8 m tavern | 3.5 | – | Integration: fail the export check if any ring model falls back |
OK as they are: fountain ×1.45 (9.0 × 5.9 m), lamp_globe 4.27 m, bench (1.90 long, back 1.08), barrel 1.01, crate 0.80, hedge
1.12, topiary 2.2–2.7, urn 1.19, signpost 2.85, well, swing 2.81, garden arch 3.41, waystone 3.39 (could be 4), cart, hay.
Check by eye (bounds include items on top): picnic_table and patio_table 1.16 m total: the table top must be 0.78–0.85 m.
Housing kit: wall 3.74 m (2.0 P, good), door_leaf 2.89 × 1.26 (target 2.5–2.7), room roofs 7.05 / 7.95 / 9.65 m (good),
furn_table 0.97 m (target ≤ 0.85), chair 1.10, bed 1.17 × 2.23, fireplace 3.42 × 1.98 (good).

### 3.3 Prioritised fix list
1. **Camera default** (§2.1): pitch −8…−10°, distance 5–6 m. One file, biggest change in read. *(Movement/Player)*
2. **Village plan**: paving Ø 34 → 24 m; plaza facades to 15–18 m from the centre (now ≈ 26); the rest on two streets 6–9 m wide;
   neighbours 1.5–3.5 m apart. *(World)*
3. **Replace the four KayKit stations** with real architecture hosted at the matching shop (wardrobe→tailor, market→general
   store arcade, cooking→tavern/bakery lean-to, workbench→carpenter). Removes P14, most of P18. *(Systems + World + Lookdev)*
4. **Trading booths** 1.69 m → 3.4–4.2 m; **Great Hearth** 1.72 m → 3–3.5 m. *(Social, World, Lookdev)*
5. **Second storey** on bakery and florist; **library tower +5–6 m**; smithy chimney to 12–13 m. *(Lookdev)*
6. **Scenery trees** to 14–20 m (floor ×1.5), tall narrow fir rebuild, elder 24–28 m. *(Lookdev, World)*
7. **Fence family** ×0.78–0.82, bollard ×0.72, mailbox ×0.75, lamp_post ×1.2, lantern_post ×1.6. Fix in the GLBs, not per call. *(Lookdev)*
8. Cottage doors 3.0 → 2.6 m and sills → 1.0 m at the next building rebuild. *(Lookdev; low urgency)*
9. Farm buildables off KayKit miniatures (windmill, barrel, crate). *(Farm/Housing, Art)*
10. Add `tools/envaudit/scale_audit.py` to the art pre-review step; any new prop outside §2 needs a note saying why.

---
## 4. Terrain (P20)
**Silhouette and sculpting**
1. Three amplitude bands, all present in every view: macro (valley rim 25–45 m high, hills 8–15 m at 80–120 m wavelength),
   meso (knolls, hollows, banks 2–4 m at 20–40 m), micro (0.2–0.5 m at 4–8 m, except on building pads and plots).
2. **The village is not a disc at y = 0.** Give it three levels: plaza 0 m; an upper terrace +1.8–2.4 m on the north side (tavern or
   library on it) with a 1.6 m+ wide stone stair of 9–12 steps and a planted retaining wall; a lower lane −0.8 to −1.2 m towards
   the south gate or lake. Lawns undulate ±0.3–0.6 m. Building pads stay flat and the stone plinths (§2.2) take up the slope.
3. **Terraces and cliffs instead of smooth lumps.** On slopes steeper than 40°, replace the heightfield face with rock meshes: big
   chunky planes with soft painted gradients (ref_02, ref_03), 3–6 modular cliff pieces 6–12 m, rotated and scaled 0.8–1.3.
   Soft terrace steps of 3–5 m on the hills with grass tops and rock risers. Outcrops of 3–7 boulders at ridge lines and bends.
4. **Paths dip and curve**: sunk 0.10–0.20 m below the verge with a raised lip; S-bends so no more than 40 m is visible ahead;
   width varies ±20 % and widens at junctions; stone steps or log risers where steeper than 15°; a bend, crest or object ends every view.
5. **Layered depth**, every hero view: a foreground frame (trunk, branch, fence, rock) within 8 m; the subject at 10–40 m; three
   hill planes behind, each 15–20 % lighter and bluer (haze `#A9B4E0`); mountain silhouettes last. Rim trees are soft masses, not items.
6. Ride height: the terrain mesh stays 1 m cells; add 0.5 m cells or separate edge meshes only where a path, stair or shore needs it.

**Texture blending**
1. Height-blended splats using the existing `<set>_height.png` (grass grows from the joints of cobble and flagstone first).
2. Per-pixel masks from a mask texture (2048² over the 448 m mesh ≈ 0.22 m/px) with a noise-warped threshold, not per-vertex
   colours on the 1 m grid. This removes zig-zag path edges.
3. Anti-tiling: each layer sampled at two scales (2 m and ≈14 m) and mixed; a world-space macro tint (40–60 m wavelength,
   ±6–8 % value, ±4° hue); slightly drier grass on crests and south slopes, lusher in hollows and near water.
4. Slope rules: > 30° grass thins to dirt, > 40° rock mesh. Under trees: forest-floor layer in a soft disc 1.2× the canopy radius.
5. Follow STYLE_GUIDE §0: value variation inside a layer ±5–10 %, no hard lines.

**Edges**
- Paths: three bands over 0.8–1.4 m (packed dirt → worn dry grass → grass), grass height fading to zero across it, tufts and
  stones invading the path, 2–4 pebbles per metre of edge, taller unmown grass against fences, walls, rocks and posts.
- Plaza: the outer 1–1.5 m of paving breaks into separate stones with grass and clover between (mesh stones, not only texture).
- Water: a shallow shelf 2–4 m wide at −0.2 to −0.5 m before the drop; a bank lip 0.2–0.4 m with overhanging grass; a wet darker
  band 1–1.5 m; soft foam; reeds in clumps of 3–7 in sheltered bays, lily pads in still corners, boulders at points. No shoreline
  runs straight or at constant sand width for more than 10 m.

---
## 5. Grass and ground cover (P21) — recipe for Godot 4.5
Principles from the public breakdowns: draw blades with instancing and animate them in the shader; group blades with noise so
height, colour and lean vary in clumps rather than per blade; lighten from root to tip; bend normals so a field shades as one soft
surface; take the grass colour from the ground under it; drop shadows from grass; swap to a painted ground far away.

**Blade and clump meshes** (leaf-shaped, like ref_05: wide, soft, slightly curved; no spikes)
| LOD | use | mesh | blade size |
|---|---|---|---|
| L0 | 0–20 m | clump of 6 blades, 3 segments each (≈ 36 tris) | 0.28–0.48 m tall, 6–9 cm wide |
| L1 | 20–45 m | clump of 4 blades, 2 segments (≈ 16 tris) | width ×1.6 |
| L2 | 45–80 m | 2 crossed wide blades (≈ 8 tris) | width ×2.2, height ×0.8 |
| beyond | terrain only | grass layer albedo carries a soft painted blade pattern in the same colour | – |

**Density (High preset; Medium ×0.7, Low ×0.4)**
| ring | clumps/m² | ≈ blades/m² | clumps | tris |
|---|---|---|---|---|
| 0–20 m | 14–18 | 90–110 | ≈ 20 k | ≈ 0.7 M |
| 20–45 m | 5–6 | 20–24 | ≈ 28 k | ≈ 0.45 M |
| 45–80 m | 1.5 | 3 | ≈ 21 k | ≈ 0.17 M |
About 1.3 M tris around the camera before frustum culling, ≈ 0.4–0.5 M drawn. Grass budget: **≤ 2.0 ms GPU at 1080p on the target
mid-range card, ≤ 40 draw calls, no shadow casting, opaque (no alpha test)**. Measure on the owner's PC; these are starting numbers.

**Placement**
- 16 m tiles, one `MultiMesh` per tile per LOD, built only for tiles within 80 m of the camera, rebuilt a few per frame when the
  camera changes tile (thread or time-sliced). Deterministic from tile coordinate + seed, so co-op players see the same field.
- Positions: hashed jitter over the full cell (no visible rows, fixes the "mowing stripes"), random yaw.
- Per-instance custom data: clump noise value, biome mask, random.
- **Clumping:** a cellular/low-frequency noise (3–6 m cells) drives height ×0.7–1.35, lean direction and tint together. A second
  very low frequency (25–40 m) makes whole patches taller meadow or shorter lawn.
- **Masks:** zero height on paths, paving, building pads, water and steep rock, fading over 0.6–1.0 m; ×0.6 height under dense
  canopy; ×1.3–1.6 against walls, fences, rocks and at the water bank.
- LOD crossfade by shrinking blade height to zero over the last 15 % of each ring in the vertex shader (no dither, no pop).

**Shader**
- Root colour = the terrain colour at that world position: sample one shared world "ground tint" texture (1024², baked from the
  splat result, updated when the terrain changes) in both the terrain and grass shaders. Distant grass then equals ground.
- Tip colour = root × 1.20–1.30, hue shifted 6–10° towards yellow; clump tint ±6 % value. Palette: root `#5E9A3A`, tip `#A5C955`
  at most. No lime.
- Root darkening 20–25 % with a lavender tint (never black). Normals: 80 % terrain/up normal, 20 % blade normal. Backlight term
  towards the sun for warm glowing tips at golden hour. Roughness 0.8, specular low.
- **Wind:** two scrolling world-space noises: gusts (≈ 20 m wavelength, 1.5–2.5 m/s) and flutter (≈ 1.5 m). Offset ∝ height²,
  max 0.12–0.18 m at wind 1. Add +8–12 % tip brightness on the gust crest so visible waves roll over the field (ref_05).
  Drive from the existing weather wind value.
- **Player push:** blades within 0.8 m of the player lean away (one global uniform per nearby character, up to 8).
- Receives shadows; does not cast them.

**Flowers and ground clutter** (calm beats confetti)
- Flowers in drifts: 3–7 clusters of one species per drift, 2–3 species per biome, covering 2–4 % of ground (meadow 8–12 %).
  Tall accents (lupin 0.7–1.0 m) on crests and in foregrounds; tiny white/yellow heads 0.5–1.5 per m² inside drifts only.
- Clover/low-leaf patches of 4–10 m² (flat 10 cm cards) breaking the blade field; ferns and mushrooms in shade and at trunk bases.
- Fallen leaves under autumn trees and petals under blossom: flat cards 20–40 per m² inside the canopy radius, a few drifting.
- Pebbles along path edges (2–4 per m), small stones in groups of 3, twigs and a log every 150–200 m² in woodland.
- All of it instanced with the same tile system and a 40–60 m range.

---
## 6. Density and composition (P22, P15, P8): lived-in and breathable
**Breathable = dense edges, calm centres.** Detail gathers where surfaces meet (building bases, path edges, water, tree feet,
corners) and open ground and sky are left clean between. Target in an eye-level shot: sky 25–35 %, calm ground 20–30 %, the rest
layered content.

**Focal points and landmarks**
- One hero per space. Plaza: the fountain (Ø 7–9 m, 5–6.5 m tall, moving water, sparkle, night lights), sat slightly off the
  paving centre if needed so the lanes curve around it. Add a sit-on rim, four planters and two lamp pairs.
- A tall landmark ("weenie") ≥ 17 m visible from every path into the village: library tower or windmill, plus chimney smoke.
  One landmark per biome visible from the village exit (elder tree, quarry crane or rock spire, lake boathouse, meadow ruin arch).
  Moving cues help: smoke, birds, spinning blades, fireflies.
- Travelling, something new should pull the eye every 30 seconds or less: a bend, a bench under a tree, a shrine, a bridge.
- Clear the sightlines: no decorative tree may hide a landmark from its approach path.

**Village plan**
- Arrival sequence from the south gate: gate arch → 35–45 m street with cottages and gardens on both sides, slightly bent so the
  plaza is hidden → the street opens and the fountain appears with the tavern behind and the tower above. Move the first spawn to
  the gate, facing up the street.
- 5–6 buildings on the plaza (tavern, general store, bakery, tailor, florist, library), eaves stepping 3.5 / 7 / 9 m. Cottages,
  smithy and carpenter on the streets. Rotate fronts ±5–12° off the radial line; vary setbacks 0–2.5 m; let two buildings share a
  wall or an arch.
- Skyline rule: any 90° view from the fountain shows three height tiers (cottage 7–8 m, shop 10–12 m, landmark 16 m+) with trees
  of 14–20 m rising behind the roofs.

**Layering** (every hero shot): foreground element within 8 m, overlapping the subject; midground subject; two or more background
planes. Bunting, string lights, branches and awnings cross the upper frame.

**Clutter budgets** (group props in vignettes of 3–7: one tall, two medium, the rest small; odd counts; never even spacing)
| area | budget |
|---|---|
| Plaza (Ø 24 m) | fountain; 1 shade tree with ring bench; 4–6 lamp posts; 6–8 benches in 3 groups; 4 raised beds; 6–10 topiary/planters; 2–3 stalls; ≥ 4 spans of bunting/string lights; 6–8 vignettes (25–40 props). **≥ 40 % of paving stays clear**: 3 m lanes to each exit and one 8 × 8 m event quadrant |
| Each building frontage | step + door lantern + hanging sign + 2 window boxes + ivy or climber + 1 vignette of 3–5 props + a 1–1.5 m garden strip with low fence or hedge + a tree or tall shrub breaking the roofline: **10–16 pieces** |
| Back and sides | wood store, water barrel, washing line, cart, veg patch: 4–8 pieces, so no wall is blank |
| Street | something vertical every 8–12 m (lamp, tree, sign, post); a pause point every 20–30 m (bench, well, cart, shrine) |
| Village lawn | 30–40 % of the village area is calm lawn with grass, a flower drift and one feature per ≈ 400 m² |
| Wild valley | trees in groves of 5–12 with clearings; per area 70 % one species, 25 % a second, 5 % an accent; young trees and shrubs at grove edges stepping tall → mid → low; rock groups of mixed sizes |

**Where to leave space:** the event quadrant; lawns either side of the arrival street; the meadow crest; the lake surface; the sky.
Do not fill these.

---
## 7. Wayfinding and signage (P18) — no floating text in the world
1. **Hanging shop signs**: wrought-iron bracket, shaped wooden board with a carved and painted icon on both faces (bread, anvil,
   needle and thread, flower, mug, scales, book, saw, fish). Two or three flat colours, icon ≥ 0.6 m, bottom edge 2.6–3.0 m,
   swings slightly in wind, small lantern above. Readable at 30 m.
2. **Station signs**: a carved post 2.3–2.6 m with a shaped icon board (pot = cooking, hammer and saw = workbench, hanger =
   wardrobe, basket = market) fixed to the station structure or beside it. Icons are part of the mesh/texture. Remove both
   `Label3D` faces in `stations.gd _sign` and `gp_assets.build_sign`, the "Trading Post" and booth labels in `social_world.gd`,
   and the gate labels in `world_village._village_gate`.
3. **Fingerposts** at junctions: arms with burnt-in icons (tree, pickaxe, fish, flower, house for the Home Gate) and a painted
   band in the biome colour. One at each plaza exit and each fork.
4. **Lettering** only as paint or carving on a surface (the gate beam "Hearthvale", a shop fascia), authored into the texture or
   as a flat decal mesh with margins, wood-burn or cream paint, no outline, lit by the scene. Player-facing names live in the UI.
5. **Prompts**: the interact prompt is screen-space UI, shown only inside the interact radius (3–4 m) and when roughly facing;
   the object gets a soft glow ring (ref_05), not a label. Booth owner names appear in the prompt, not above the booth.
6. **Wayfinding without signs**: path material hierarchy (cobble = village, flagstone = to homes, dirt = wild); lamps on main
   routes only; one roof/awning colour per shop (STYLE_GUIDE §5); lit windows and smoke at night; a landmark at the end of each path.
7. Needs from Art: sign icon set as 512² painted, carved-look textures (alpha), same drawings as the UI icons for consistency.

---
## 8. Acceptance checklist for environment shots (Art Director)
Shots are taken with the **gameplay camera** (default distance and pitch, eye-level framing) with a player figure in frame.
1. **Scale figure:** a 1.86 m character is in frame; every door is taller than the character by 0.6–0.8 m (landmarks more); no
   stall, booth, pavilion or station roof is under 3 m.
2. **Look up:** from 6 m in front of a building the eaves are above the horizon line; from the plaza centre at least one roof
   breaks the top third of the frame.
3. **Storeys:** at least one two-storey building and one landmark ≥ 16 m are visible; three height tiers in view.
4. **Trees over roofs:** scenery trees rise above the cottage ridges somewhere behind the buildings.
5. **Ground cover:** within 15 m of the camera no bare ground shows through the grass except on paths; grass colour matches the
   ground at the fade distance; no rows, no lime.
6. **Edges:** no hard line between path/paving/water and grass; the three-band edge and edge clutter are present.
7. **Terrain:** the ground in view is not one flat plane; there is at least one level change (stair, bank, terrace, dip).
8. **Layers:** a foreground element overlaps the subject, and there are two or more hazed background planes.
9. **Focal point:** one clear hero (fountain, landmark, tree) on a third; no second element competing.
10. **Lived-in but calm:** every visible frontage has its 10+ dressing pieces in groups; ≥ 40 % of the plaza paving and
    25–35 % sky are left clear; no evenly spaced rings of props.
11. **No placeholders, no floating text:** zero KayKit meshes, zero untextured or procedural box props, zero `Label3D` in the world.
12. **Style guide intact:** warm key, lavender shadows, soft textures, palette §5; the frame still passes when blurred to 64 px
    wide (reads as big simple shapes with a clear light side and shadow side).

---
## 9. Sources (public pages only; no game files opened)
Scale and cameras
- GamesRadar, "Why are the doors so big in video games? Some developers explain" — https://www.gamesradar.com/why-are-the-doors-so-big-in-video-games-some-developers-explain
- World of Level Design, UE5 guide to scale and dimensions — https://worldofleveldesign.com/categories/ue5/guide-to-scale-dimensions-proportions.php
- Forced perspective on Main Street (ground floor full size, upper floors smaller) — https://duchessofdisneyland.com/tips-and-trivia/forced-perspective/
- 80 Level, "Simple stylized environment: scale and mood" (repeating elements show floor count, larger far objects, fog for distance) — https://80.lv/articles/simple-stylized-environment-scale-and-mood/
Grass and foliage
- Hexaquo, "Grass rendering series part 2: full-geometry grass in Godot" — https://hexaquo.at/pages/grass-rendering-series-part-2-full-geometry-grass-in-godot/
- 2Retr0/GodotGrass (MultiMesh grass after the Ghost of Tsushima talk) — https://github.com/2Retr0/GodotGrass
- Stylized Station thread on the Ghost of Tsushima grass talk — https://threadreaderapp.com/thread/1688939411575119872
- GDC Vault, "Procedural Grass in 'Ghost of Tsushima'" (session page) — https://gdcvault.com/play/1027214/contactUs
- 80 Level, "Forest Waypoint in UE4" (three-plane grass cards, grass taking terrain colour, canopy normals from a sphere) — https://80.lv/articles/forest-waypoint-in-ue4-creating-stylized-landscape-and-materials
- 80 Level, "Stylized nature: vegetation, animation, shaders" (leaf clusters, wind from a panning world noise, grouping plants) — https://80.lv/articles/stylized-nature-vegetation-animation-shaders
- 80 Level, "Green, green grass of Tunnel" (grass colour mapped from the landscape) — https://80.lv/articles/green-green-grass-of-tunnel-creating-vibrant-stylized-nature-in-ue4
- Godot Shaders, stylized MultiMesh grass examples — https://godotshaders.com/shader/stylized-multimesh-grass-shader/
Composition and wayfinding
- Game Developer, "A taxonomy of weenies: the landmarks that define Ghost of Tsushima" (tall landmarks, breadcrumbs, 30-second rule, clear sightlines) — https://gamedeveloper.com/design/a-taxonomy-of-weenies-the-landmarks-that-define-i-ghost-of-tsushima-i-
Palia and Dreamlight Valley (official notes and interviews read)
- Palia patch notes 0.194 (new plot flora and planters, a village flower event; nothing on rendering) — https://palia.com/news/patch-194
- VICE interview with Singularity 6 (single-player spaces allowed bolder level design, vistas and lighting) — https://www.vice.com/en/article/world-of-palia-is-a-wonderful-place-and-i-got-to-chat-with-singularity-6-about-what-makes-it-special-interview/
- MassivelyOP interview on Palia (hand-crafted world, every player gets a housing plot) — https://massivelyop.com/2023/08/02/singularity-6-interview-palia-stakes-its-claim-as-the-cozy-cottagecore-sandbox-to-beat/
- ArtStation, Palia early visual development by a former concept artist (shape language studies) — https://jandrew.artstation.com/projects/blo5dE
- Screen Rant interview with Gameloft on Dreamlight Valley (calm pacing, time-of-day and weather ambience) — https://screenrant.com/jorge-peirano-claire-llewellyn-interview-disney-dreamlight-valley/
Honest gap: neither studio has published a technical breakdown of its grass, terrain or scale metrics that I could find. The
numbers in §2, §4, §5 and §6 are our own targets, derived from the general sources above, the owner's reference images (mood)
and the measurements in §3. Enclosure ratios in §2.4 are a common urban-design rule of thumb, not taken from a cited page.
