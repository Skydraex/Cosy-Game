# Owner's reference board (20 Dec) — THE visual target
Images: team/review/references/ref_01..19.png (owner-supplied screenshots of Palia and Disney Dreamlight Valley).
Mood/quality reference ONLY — never copy specific designs, characters, logos or layouts (no Disney characters, no Palia assets).
Not shipped, not committed to git.

## What makes them work (match these qualities)
**Sky & light (ref 01, 02, 04, 08):** saturated cerulean sky; huge soft volumetric cumulus clouds with warm-lit tops and
lavender undersides; strong warm sun with cool blue-violet shadows (never grey); gentle aerial haze turning distant
mountains blue-lilac; rim light everywhere; bloom on lights; magical particle motes in the air.
**Trees & foliage (01, 03, 04, 13):** canopies are dense clusters of individual painted LEAF CARDS (alpha-cut leaves with
painted gradients), not blobs; leaves catch light at edges, darker inner volume; visible branch structure; trunks with
painted bark, roots flaring into the ground; colour variety (green, gold-autumn, blossom pink, blue-teal). Fairy lights and
paper lanterns hung in trees (04).
**Ground (01, 02, 03, 05):** tall dense stylised grass blades that sway, lighter tips, darker roots; patches of flowers
(purple lupins, tiny white/yellow flowers); flagstone and cobble paths with soft edges blending into grass; mossy rocks.
**Rock & cliffs (02, 03, 04):** big chunky faceted planes with soft painted gradients and lavender shadows — stylised,
readable silhouettes; ruins/columns with gold trim inlays.
**Buildings & plaza (16, 17, 18, 19):** cobbled plazas with patterned paving, fountains as centrepieces, topiary hedges,
iron lamp posts with glowing globes, benches, raised flower beds with stone borders, wrought-iron railings; facades with
columns, carved trims, lit windows and doors, shop windows.
**Interiors (06, 07, 12, 13, 14, 15):** chunky exaggerated hand-painted furniture — plank wood with bright painted edge
highlights, bolts/iron bands, worn corners; patterned rugs and wallpaper (stripes); MASSIVE cozy clutter: books, candles,
bottles, potions, plants, hanging herbs, clocks, framed paintings, lanterns, plushies; warm pools of candle/lantern light
against cooler walls.
**Characters (09, 10, 11):** stylised-realistic Disney proportions; large expressive eyes with thick lashes, eyeliner,
coloured irises with catchlights; defined brows; blush and soft makeup; glossy defined lips; small nose; voluminous hair
with big curls/waves made of many sculpted strands; clothing with real fabric detail (denim stitching, pockets, rolled
cuffs, lace, ruffles, embroidery), glossy subsurface skin.
**Magic & VFX (08, 10, 05):** glowing particles, sparkle trails, soft glow halos on interactables (05: glowing pickup orb
with ring), firefly motes, light shafts.
**Grading:** rich saturation, warm/cool contrast, soft vignette, filmic tonemap, slightly lifted shadows (never crushed or grey).

## Face references from the owner (20 Dec 19:00) — ref_20, ref_21, ref_22 (mood only, never copied, not in git or builds)
Owner on our round-4 face (eyekit_4_bust.png): "Faces do look a lot better... the face that we currently have is good. I just think it could do with some extra work." These refs show the lean he wants: more Disney-style. Keep round 4 as the base and refine towards:
1. DESIGNED SHAPES on top of the smoothness: gentle cheekbones, a shaped jaw and chin (heart-shaped or softly angular, adult), a nose with a designed form (small wedge with a defined tip and a hint of bridge) rather than a featureless button.
2. EYES with life: upper lid covering roughly the top quarter to third of the iris (relaxed, never a stare); large deep-coloured iris with one big catchlight and a small second one; thick dark upper lash line that reads as graphic liner with a small wing; visible lid crease; almond shape tilted slightly up.
3. BROWS: thicker, bolder, clearly shaped (arch and taper), a little darker than the hair, posed with a touch of expression.
4. MOUTH: defined lips with a clear cupid's bow and corners, natural warm tint; default expression a soft smile or slight smirk; open smile shows teeth.
5. ADULT read and VARIETY: slightly longer lower face, neck and jaw definition; different eye shapes, noses, jaws, ages; facial hair and glasses as options.
6. SHADING: matte painterly skin (no waxy gloss), warm blush, darker lid tone, subtle contour under cheekbone and jaw, rim light.
7. HAIR: chunky sculpted clumps with graphic tips and a matte painted finish; less glossy than our Cycles renders.
Never copy these characters; our designs stay original.

## Village references from the owner (22 Dec 13:47) — ref_23 (village vista), ref_24 (gate) — mood only, never copied, gitignored
Sent as "this is the village I want the feel of". These two frames answer most of the owner's v0.1 complaints (P19 scale, P20 terrain, P21 grass, P22 density, and the camera). What they do that we do not:

1. CAMERA. Close behind the player, roughly shoulder height, near level or slightly up. The player reads as a solid figure in the lower-left third; buildings tower over them. This alone is most of the "buildings look character height" problem — see ENV_BRIEF §2.1.
2. SCALE, measured against the player in frame. The gate in ref_24 is about 4–5 player-heights to the lintel, and its columns are about a player wide. Buildings are 2–3 storeys with steep roofs; the tower in ref_23 is 6–8 player-heights. Nothing in frame is player-height except fences and lanterns.
3. LAYERED DEPTH. Foreground hill (dark, simple), mid village (detailed, warm), far mountains in three fading planes, sky above. Everything distant desaturates towards the sky colour. Our valley has no far planes and no aerial perspective.
4. WARM LIGHTS IN COOL AMBIENCE. Twilight is lilac-blue everywhere; every lantern, window and brazier is a warm orange point. That contrast is what reads as cozy. Dozens of light sources, all attached to something — posts, brackets, eaves, hanging strings.
5. BIG LANDMARK TREES. Canopies are huge, chunky and rounded, in several colours (pink, cream, rust) at varied heights, some taller than the buildings, some overhanging paths. Trunks are thick and sculpted with visible roots.
6. GROUND. Irregular flagstone paving with varied stone shapes and sizes, soft edges where it meets grass and snow. Grass is a dense mid-green mat, not blades sticking out of flat colour. Snow sits ON things (roof ridges, branches, fence rails, the gate lintel) as thick rounded caps, not a white texture.
7. DECORATION EVERYWHERE. Hanging lanterns in rows, cloth tassels, carved emblems, rope, brackets, signs, fences, planters, small walls, steps. Almost no empty surface, yet it reads calm because the palette is tight.
8. SILHOUETTE AND TERRAIN. Rolling hills with real elevation change; paths dip and curve; retaining walls and steps where ground levels meet; nothing is a flat pad.
9. SEASONAL STATE. Snow is layered over the normal world rather than a separate map — worth designing for (later, not now).
