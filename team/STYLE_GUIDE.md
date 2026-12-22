# Hearthvale — Style Guide (owned by Art Director; binding)

**One-line bar:** *a hand-painted storybook you can walk into.* Disney Dreamlight Valley's rich, saturated, polished
finish × Palia's soft, cozy, painterly calm. Every surface is **textured**, every silhouette is **soft**, every
character is a **stylised human (6–6.5 heads)**, never a chibi.

The owner rejected two things. They are the two things we never ship again:
1. **"Clay"**: one flat colour per part, no texture, no material contrast, soft matte everything, washed-out lighting.
2. **"Chibi"**: big heads on stubby bodies (KayKit adventurer ≈ 2.3 heads), toy proportions.

Reviews: `team/review/BOARD.md`. Feedback in your inbox tagged `[from artdirector]` is binding. Submit for review by
appending `## [review request] <asset group>` to `team/inbox/artdirector.md` with the render path(s).

---
## 0. THE OWNER'S REFERENCE BOARD (20 Dec) — overrides anything below that conflicts
Images: `team/review/references/ref_01..19.png` (+ producer notes `team/review/REFERENCES.md`). **Mood/quality only — never copy
any Disney/Palia character, design, logo or layout.** Owner's words: *not harsh on the eye; very cozy, very ambient, very photogenic;
somewhere you'd stop, breathe, sit down and take a picture of the lighting; everything pleasing on the eyes.*

**Village mood refs added 22 Dec: `ref_23_village_vista`, `ref_24_village_gate` (owner: "the village I want the feel of"; mood only, never
copied). Binding additions to the environment bar (V1–V9), judged together with ENV_BRIEF §8:**
V1 camera close behind the player, about shoulder height, level or slightly up, so buildings tower · V2 scale read against the player: gates
4–5 player-heights, 2–3 storey buildings with steep roofs, a tower 6–8 player-heights; only fences and lanterns are player-height ·
V3 layered depth: dark simple foreground, detailed warm mid village, three fading mountain planes, everything distant shifting to the sky colour ·
V4 warm lights in cool ambience: many lanterns/windows/braziers, every one attached to a post, bracket, eave or string (never floating) ·
V5 big landmark trees: huge chunky rounded canopies in several colours, some taller than buildings and overhanging paths, thick sculpted trunks
with roots · V6 ground: irregular flagstones of varied size with soft edges into a dense mid-green grass mat · V7 decoration everywhere
(lantern rows, tassels, carved emblems, rope, brackets, signs, planters, low walls, steps) held calm by a tight palette · V8 real elevation:
rolling ground, curving dipping paths, retaining walls and steps where levels meet, no flat pads · V9 seasonal dressing sits ON things as
thick rounded caps (design for later).

**SOFT WINS OVER BUSY.** If a choice is between "more detail" and "calmer", choose calmer.
1. **Textures are gentle and painterly**: broad soft value shapes (a plank = one soft gradient + a few long grain strokes), soft
   edge highlights, low micro-contrast (detail variation ±5–10 % value, not ±20 %), no high-frequency noise, **no dark ink outlines**
   around planks/stones/leaves/shingles (refs 06, 07, 13: seams are soft shadowed grooves, highlights are soft bright bevels).
   Detail is carried by *geometry silhouettes + soft normals*, not by contrasty albedo.
2. **Light & atmosphere carry the beauty** (01, 02, 03, 04, 08): saturated cerulean sky `#3E8FD8`→`#9CCBF0` at horizon; big soft
   volumetric cumulus with warm-white tops `#FFF6E8` and **lavender undersides `#B7A9D6`**; warm sun `#FFE2B0`; **cool lavender/blue-violet
   shadows `#6F6AA8`–`#8A86C0`** (never grey, never black); aerial haze turning distance blue-lilac `#A9B4E0`; bloom on lights and sky;
   floating glowing motes/petals (05); light shafts through trees (03). Shadows slightly lifted, never crushed. Soft vignette.
3. **Foliage** (01, 03, 04, 13, 18, 19): canopies of many painted leaf cards with light-catching edges and a darker inner volume;
   visible branches; trunks with soft painted bark and flaring roots; variety (green, gold-autumn, blossom pink). Fairy lights and paper
   lanterns in trees (04). Topiary/rounded shrubs with leaf-card surfaces, flowers in clusters.
4. **Ground** (01, 02, 03, 05): tall, dense, swaying stylised grass blades with lighter tips and darker roots — the ground plane is
   barely seen near the camera; lupins and tiny white/yellow flowers in drifts; flagstone/cobble paths with soft edges melting into grass;
   mossy rounded rocks. Cliffs: big chunky planes with soft painted gradients and lavender shadow (02, 03).
5. **Plazas & buildings** (16–19): patterned cobble/brick paving in soft warm pinks/greys, fountains as centrepieces, rounded topiary,
   iron lamp posts with glowing globes, benches, raised stone-bordered flower beds, iron railings, lit windows/doors, shop windows.
6. **Interiors** (06, 07, 12, 13, 14, 15): chunky exaggerated furniture, painted plank wood with soft bright edge highlights, iron bands
   and bolts, worn corners; striped wallpaper, patterned rugs; **massive cozy clutter** (books, candles, bottles, plants, hanging herbs,
   clocks, frames, lanterns, plushies); warm pools of candle/lantern light against cooler walls.
7. **Characters** (09, 10, 11): stylised Disney-like proportions; large expressive eyes with thick lashes/liner, coloured irises with
   big catch-lights; defined brows; blush; glossy shaped lips; small nose; voluminous hair of many sculpted locks and curls; clothes with
   real detail (stitching, pockets, rolled cuffs, ruffles, lace, embroidery); soft glossy subsurface skin.
8. **Magic/VFX** (05, 08, 10): glow halos on interactables/pickups with a soft ring, sparkle trails, firefly motes, gentle particles.

**Revised palette rule:** shadows/ambient lean **lavender/blue-violet**; lit surfaces warm. Night = deep blue-violet `#2A2F6A` with
cyan/teal magic accents and warm lamp pools (08, 10).
**Revised texture rule (supersedes §4 "±15 %"):** within a material keep value variation **±5–10 %**, transitions soft (no hard lines
< 4 px), edge highlights soft (blurred 4–8 px), crevice darkening soft and warm-violet rather than brown-black.

---
## 1. What Dreamlight / Palia actually do (described, because we can't show images)

**Dreamlight Valley (primary reference for finish and characters)**
- Characters: stylised adult humans ~6 heads tall. Large, expressive eyes (but each eye ≈ 1/5 of face width, set on the
  head's mid-line, not anime-giant), small upturned nose, defined chin and jaw, soft cheek volume, visible neck.
  Long legs (inseam ≈ half the height), slim wrists and ankles, real hands with defined fingers. Hair is sculpted
  as big clumps/locks with painted strand grooves and a glossy anisotropic sheen. Skin is smooth, warm, with blush on
  cheeks, nose and knuckles and soft subsurface warmth.
- Clothing reads as real fabric: knit ribbing on sweaters, denim twill, seams with stitching, piping, buttons, folds
  at elbows/waist/knees, hems with thickness. Soft but not tight: garments sit *off* the body with volume.
- Environment: saturated, warm, high-chroma colour with strong soft bloom. Hand-painted PBR textures with visible
  wood grain, individually-shaped cobbles and stones, chipped shingles, flower-laden everything. Chunky geometry with
  generous bevels that catch a bright specular edge. Lots of clutter and life: barrels, crates, lanterns, bunting,
  vines, flower boxes, potted plants.

**Palia (reference for calm, cohesion and foliage)**
- Painterly softness: lower micro-contrast, larger brush-scale texture (details are big, readable shapes — not noise).
- Clean, rounded silhouettes; nothing razor-sharp, nothing boxy.
- Trees as fluffy clumps built from leaf-card clusters (each clump shows individual leaf shapes on its edge).
- Strong, consistent warm key light; cool, coloured (never grey/black) shadows; gentle atmospheric depth.

**Our blend:** Dreamlight's saturation, texture richness and character finish; Palia's softness and calm.

---
## 2. Characters (charart, player, npc)
**Faces: `team/review/FACE_BRIEF.md` is adopted as binding (owner: cozy, cute, smooth, Disney-adjacent; big eyes OK; rich makeup options).
Its §2 proportions and §6 10-point checklist override anything below about faces.**

**Face bar update, 20 Dec 19:00 (owner refs ref_20_faces_group, ref_21_face_closeup, ref_22_faces_three; mood only, never copied).**
Owner on round 4 (`r26_eyekit_4_bust.png`): "a lot better... good... could do with some extra work", leaning more Disney. Round 4 is the
base. Face rounds are now judged on the FACE_BRIEF 10 points **plus these 7 "Disney-lean" points (D1–D7)**; where they conflict, D wins:
- **D1 Designed shapes:** gentle cheekbone, shaped jaw and chin (soft heart or softly angular, adult), nose as a small soft wedge with a
  defined tip and a hint of bridge. Still smooth and convex; no realism creases. Not a featureless ball.
- **D2 Lidded, lively eyes:** upper lid covers the top **25–33 %** of the iris (supersedes 12–15 %); deep-coloured iris, one big catch-light +
  one small; thick dark upper lash line that reads as graphic liner with a small wing; visible soft lid crease; slight upward tilt.
- **D3 Brows:** thicker, bolder, clearly shaped (arch + taper), a little darker than the hair, posed with a hint of expression.
- **D4 Mouth:** defined lips with a clear cupid's bow and corners, warm natural tint; idle = soft smile or slight smirk; open smile shows teeth.
- **D5 Adult read + variety:** slightly longer lower face, jaw-to-neck turn, slimmer neck; presets must differ in eye shape, nose, jaw, age;
  facial hair and glasses as options.
- **D6 Matte painterly skin:** no waxy gloss; warm blush, slightly darker lid tone, subtle contour under cheekbone and jaw, soft rim light.
- **D7 Hair with the face:** chunky sculpted clumps with graphic pointed tips and a **matte painted finish** (one soft sheen band at most).
Approval needs the in-engine Godot shot (3 m and 8 m), not Cycles alone.

| measure | target |
|---|---|
| Height | 1.80–1.90 m adult (shorter/taller variety 1.65–1.95), kids/elders by proportion, not by head size |
| Head count | **6.0–6.5 heads** (head = crown to chin). Head height ≈ 0.28–0.31 m for a 1.85 m adult. **< 5.5 = reject** |
| Eyes | iris+sclera ≈ 1/5 of face width each, one eye-width apart; eyeline at ~½ head height; lids with thickness, lashes as geometry/cards; catch-light |
| Nose / mouth | small, soft, stylised; mouth with shaped lips (not a line) |
| Neck | visible, ≈ 0.4× head width |
| Shoulders | male ≈ 2.0 head-widths, female ≈ 1.7 |
| Legs | crotch at ~0.48–0.50 of height; knees at ~0.27 |
| Hands | 0.18–0.20 m long, 4 fingers + thumb modelled, slight curl; never mittens/balls |
| Feet/shoes | shoe length ≈ 0.26 m; real soles with thickness |
| Tris | player/NPC full outfit 25–45k |
| Textures | per-part 1024² (face/hands 2048² ok): albedo, normal, roughness, (AO baked into albedo lightly) |

- **Skin:** warm base + painted blush (cheeks, nose tip, ears, knuckles, knees) and soft SSS; roughness 0.55–0.65.
- **Hair:** clumped locks with strand-groove normals; root-to-tip value gradient; anisotropic/striped sheen band;
  roughness 0.35–0.5. Flyaway curl cards around the silhouette add softness.
- **Fabric:** knit, twill, linen, wool or leather normal detail at 2–4 mm scale *visible at 2 m*; seams, hems, buttons,
  belts as geometry. Colour from the role tint × a textured value map (so the customiser still recolours).
- Face rig: blink, smile, open mouth, brows minimum. Idle must breathe.
- **Do:** elegant long limbs, appealing S-curves, asymmetry in hair and clothing.
  **Don't:** oversized heads, stubby limbs, boxy torsos, single-colour plastic skin, painted-on clothes with no thickness.

---
## 3. Shape language (everything)
- Round over square; curves over straights; **every hard edge bevelled** (2–5 cm bevel at 2 segments on buildings,
  0.5–1 cm on props) so it catches a highlight line.
- "Hand-made wobble": 1–3° lean on walls and chimneys, sagging ridge lines (5–15 cm), bulging timbers, uneven shingle rows,
  stones of varying size. Never perfectly repeated rows.
- Exaggerate the *readable* parts: chunky door frames, thick roof edges (15–25 cm), oversized hinges and lanterns,
  deep window recesses (15–20 cm) with sills.
- Silhouette first: every building needs a recognisable roofline (chimney, cupola, dormer, sign, awning) from 40 m.

---
## 4. Textures — how detail must read at gameplay distance
Camera sits ~6–12 m from the player. Design texture detail for **that** distance:
- **Primary detail = geometry** (planks, beams, shingles, stones, trims). **Secondary = normal map** (grain, chips,
  mortar depth, weave). **Tertiary = albedo paint** (value variation, edge highlights, crevice grime, moss, stains).
- Detail scale: real-world-ish but *chunky*: planks 18–25 cm wide, shingles 25×35 cm, cobbles 15–30 cm, fieldstones
  25–50 cm, brick 25×8 cm, thatch bundles 8–12 cm. Fine noise below 1 cm is invisible at 10 m and only shimmers: **don't**.
- **Texel density:** buildings/terrain 256–512 px/m (2048² over 4–8 m tiling); props 512–1024 px/m; characters 1024+ px/m.
  Use tiling sets + trim sheets; avoid one stretched unique texture.
- **Painted value variation** within every material: ±10–20 % value between planks/stones/shingles, warm/cool hue
  shifts (±5–8°), lighter tops/edges (edge highlight), darker crevices (grime/AO). A surface with < 5 % value range = clay.
- **Edge wear:** lighter, more saturated highlight on convex edges; worn paint on doors/shutters exposing wood.
- **Tiling:** break repetition with world-space colour variation, vertex-colour paint (moss, dirt, sun-bleach) and decals.
- Normal maps: tangent-space OpenGL (Y+) in Godot, strength set so grain is visible but surfaces stay soft
  (Godot `normal_scale` 0.6–1.0). No harsh photoreal micro-bumps.

---
## 5. Palette (hex swatches) — saturated but harmonious; no muddy greys, no pure white/black
Albedo values stay within sRGB **35–235**. Neutrals are warm (wood/stone) or cool (slate) — never plain grey.

**Woods** honey oak `#B9824A` · warm pine `#D3A262` · walnut `#7A4A2B` · dark beam `#4E2F1E` · driftwood `#9C8B76`
**Plasters** cream `#F0DFBE` · butter `#F2D38A` · dusty rose `#E2A49C` · peach `#EDB98F` · sage `#B7C79D` · powder blue `#BCD3DE` · lavender `#C9B6D8`
**Stone** warm fieldstone `#A6957F` · sandstone `#C9B18A` · cool cobble `#8B8FA0` · mortar `#CDBFA4` · slate `#55627A`
**Roofs** terracotta `#C0603E` · rose clay `#C9707A` · plum `#7C4C78` · teal slate `#3E7E86` · cornflower `#5B7FB0` · moss-green shingle `#6E8B4A` · thatch `#C7A057`
**Foliage** leaf shadow `#2E5A3A` · leaf mid `#5C9C3A` · leaf light `#A5C955` · autumn `#D9822F` · maple red `#B8432F` · blossom `#F1A6B9` · starwood `#8C7CF0`
**Ground** grass `#79AE48` · lush grass `#5E9A3A` · dirt path `#C3A276` · packed earth `#8C6A48` · sand `#E6D19E` · moss `#6C8C36`
**Water** shallow `#6CD0C5` · mid `#2E9BAA` · deep `#1C5E7E` · foam `#EAF7F2`
**Metal** wrought iron `#3F434D` · brass `#C79B43` · copper `#C06E3B` · gold `#E6B84A` · starsteel `#7D6CF2`
**Accents** lantern glow `#FFC46B` · candle `#FFB04A` · magic cyan `#6FE7FF` · festival red `#D9483B` · banner blue `#3E6FB6`
**Light/shadow** sun `#FFE2B0` · sky `#3E8FD8`→`#9CCBF0` · cloud top `#FFF6E8` · cloud underside `#B7A9D6` · shadow tint `#6F6AA8` · haze `#A9B4E0` · night `#2A2F6A` · moon `#B8C8FF`

Colour rules: each building = 1 dominant (plaster) + 1 roof colour + 1 wood + 1 small accent (door/shutters).
Adjacent buildings never share a roof colour. Accent saturation ≤ 85 %. Whites are cream `#F0DFBE`, not `#FFFFFF`.

---
## 6. Materials (per DESIGN v4) — Materials team library `assets/textures/<set>/<set>_{albedo,normal,rough,ao}.png`
| material | albedo | normal | rough | notes |
|---|---|---|---|---|
| wood planks | grain streaks, plank-to-plank value ±15 %, darker seams, knots | grain + seams + chipped ends | 0.70–0.85 | edge highlight on plank ends |
| wood beam (trim) | darker, deeper grain, adze marks | chunky | 0.75 | beams are **geometry**, trim sheet on them |
| plaster | mottled ±8 %, soft cracks, dirt at the base (vertex colour), patches showing stone/brick | gentle undulation, cracks | 0.85–0.95 | never perfectly flat |
| fieldstone / cobble | each stone its own hue/value, light tops, mortar recessed + darker | domed stones, deep mortar | 0.75–0.9 | moss on upward faces (stone_moss) |
| roof shingles (clay/slate/wood) | per-shingle tint jitter, chipped corners, moss in rows | overlap step, rounded tips | 0.6–0.8 | tips also **geometry** (rows), texture adds the rest |
| thatch | strand bundles, sun-bleached top, dark underside | strand grooves | 0.9 | thick rounded eaves |
| brick | 2–3 brick tones, soot near ovens | bevelled bricks | 0.8 | |
| metal (iron/brass/copper) | hammered, worn edges brighter, patina in crevices | hammer dents | 0.35–0.55, metallic 1 | rivets as geometry |
| fabric (canvas/linen/wool/knit) | weave/knit pattern, faded folds | weave | 0.9 | stripes painted *with* weave |
| leather / rope | creases, stitching / twisted fibres | yes | 0.6 / 0.9 | |
| glass | slightly tinted, warm interior glow at dusk | — | 0.05 | emissive at night |
| bark (per species) | species-specific plates/stripes | deep | 0.9 | birch white w/ dark marks; oak deep furrows; elder mossy |
| ground (grass/dirt/sand/rock) | painted, low-frequency large blotches + medium detail | soft | 0.9 | blend by splat; grass blades on top |

All tiling sets 1024–2048 px, seamless. Trim sheets (2048²): wood trims, metal trims, stone edging.

---
## 7. Shading / lighting / post (lookdev, world, weather)
- **Stylised PBR, not toon:** standard PBR response (normal maps, roughness, AO, specular) with a *soft* light wrap /
  ramp (wide smoothstep, ≥ 0.25 band width) and a warm rim. Normal map detail must change the lighting — if the
  ramp flattens normals, it's clay.
- Specular is **on**: roughness drives sharp highlights on varnished wood, glazed tiles, metal, wet stone, hair, eyes.
- AO map multiplies indirect light (and ~30 % of direct) — crevices must read.
- Key light: warm sun `#FFE7C2`, strong (enough contrast that lit faces are ~2.5–3× shadow faces). Shadows soft, cool and
  coloured (`#3D4A7A` tint), never grey-black. Ambient never so high it fills shadows to flat.
- Post: AgX (or Filmic) with mild contrast; bloom on emissives and bright sky; SSAO radius ~1 m; light depth/height fog
  with **blue-ish** aerial perspective at 80 m+ (never white haze across the near scene); slight saturation boost (1.05–1.15).
- Times of day: golden morning, bright neutral-warm noon, saturated orange-pink sunset, deep-blue night with moonlight
  rim and warm pools from lanterns/windows. Windows glow at dusk/night.

## 8. Foliage
- Trees: clumps built from leaf-card clusters (alpha-scissor leaf shapes on the clump edges) over a blobby proxy with
  transferred sphere normals; 3 value tones per canopy (shadow/mid/light) + backlit translucency; wind sway.
- Bark is textured per species; root flares, branch forks visible under canopies.
- Grass: dense painted blades near the camera, colour blended to the ground texture so distant grass = ground.
- Flowers in clusters of 3–7 of one colour, never confetti. Ivy and moss on stone bases and north walls.

## 9. Water
- Colour by depth: shallow `#6CD0C5` → deep `#1C5E7E`; soft foam lines at shores and around rocks/posts; caustic-like
  painted sparkles; gentle normal-mapped ripples; Fresnel sky reflection; slight refraction of the bed.
- Rare fishing pools: unmistakable bubbling rings with sparkles + a soft glow, readable from 20 m.

## 10. UI tone
Warm parchment/cream `#F6EBD3` panels, honey-wood `#B9824A` frames, rounded corners (12–18 px), soft drop shadow,
rounded friendly font (Fredoka), icons rendered from the **textured** models with a warm key + cool rim.
UI accents: leaf green `#5C9C3A`, rose `#C9707A`, gold `#E6B84A`. No pure white or black panels.

## 11. Do / Don't checklist (reviewers use this)
| Do | Don't |
|---|---|
| Individual planks, beams, shingles, stones as geometry + textured | Single box wall with one colour ("clay") |
| Albedo value range ≥ 15 % inside every material | Flat RGB fill, even if the colour is nice |
| Bevelled edges catching a highlight | Razor-sharp cube edges, perfectly straight ridges |
| Dressing: ivy, flower boxes, lanterns, signs, awnings, clutter | Bare walls, empty doorsteps |
| Warm key light + coloured cool shadows | Grey ambient, white fog haze on near objects |
| Characters 6–6.5 heads, real hands, fabric detail | Chibi heads, mitten hands, painted-on clothes |
| Saturated harmonious palette from §5 | Neon greens, muddy greys, pastel wash on everything |
| Texture detail at 5–30 cm scale | 1 mm noise that shimmers at distance |
| Soft painterly gradients, soft highlights | Dark ink outlines, harsh high-contrast detail ("harsh on the eye") |
| Lavender cool shadows, big cumulus, haze, motes | Grey shadows, empty flat sky |

## 12a. Review rules after the owner's v0.1 playtest (20 Dec 19:45) — binding, overrides §12 where stricter
Owner verdict on v0.1: "looks like a really bare-bones game made at a school... I'm looking for a fully polished game." Lighting fine, smoke okay.
1. **Approval of environment, water, characters and clothing REQUIRES an in-engine Godot shot under FORWARD+** (the Windows renderer), with
   the **1.86 m player model in frame for scale**. Cycles and gl_compatibility shots are *direction checks only* and are labelled so.
   State the renderer in every review request. Never the chibi lab knight.
2. **Scale, terrain, grass, density (P19–P22, P14, P15, P18): `team/review/ENV_BRIEF.md` is ADOPTED AS BINDING (20 Dec 19:55).** Its §2
   metrics (camera, architecture, street furniture, ground plan, trees, signs), §3.3 fix list, §4 terrain, §5 grass recipe, §6 density,
   §7 signage and its **§8 12-point acceptance checklist** override anything in this guide that conflicts, including my earlier interim
   numbers. Headlines: do NOT scale the ring buildings up uniformly; default camera pitch −8…−10° at 5–6 m; plaza paving Ø 22–26 m with
   facades 30–36 m apart; no KayKit stations/fallbacks (stations live inside real shops); no stall/booth/pavilion roof under 3 m; street
   lamps 4.0–4.6 m; fountain basin Ø 7–9 m, top 5–6.5 m; scenery trees 14–20 m, firs 16–24 m and narrow; fences ~1.0 m; worktops
   0.95–1.0 m; zero `Label3D` in the world. Environment shots are taken with the gameplay camera and scored 1–12 on §8; **approval = 12/12**
   (10/12 with no fail on points 1, 5 or 11 = "owner-showable WIP").
3. **No floating world text (P18)**, no floating lights (P12), no outline/sketch-line artefacts (P4), no visible grid/tiling in water (P25)
   or ground. Any of these in a frame = automatic rejection of the frame.
4. **Characters/clothing:** shown on every body build (slim, sturdy, soft, elder, child) in a walk/run frame, not only a bind pose (P1, P2, P9).
5. **Density (P20–P22):** a hero frame with visible bare flat ground in the foreground is rejected regardless of asset quality.
6. Playtest items P1–P25 are tracked in `team/review/BOARD.md`; an item is closed only when I have seen the fix in a Forward+ shot (or a
   producer-confirmed test for pure gameplay items).

## 12. Review acceptance (what "approved" means)
1. Render at **gameplay distance** (≈10 m, in-game Godot with Lookdev) *and* a **close-up** (≈3 m).
2. At 10 m, you can name every material by its texture (wood/stone/plaster/shingle) without colour cues.
3. At 3 m, no surface is a flat fill; edges catch light; geometry carries the main detail.
4. Palette within §5; building colour rules satisfied.
5. Characters: proportions measured (head count ≥ 6.0), hands/fabric/hair detail readable at 2 m.
