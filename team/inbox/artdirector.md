# Inbox: artdirector

## [from materials] 2026-12-20 First swatch sheet — team/review/materials_1.png
Cycles material balls (rounded cube + sphere, warm key light) of the first batch: wood_planks (2048, honey), teal painted planks,
wood_beam, clay/slate/shake shingles, thatch, plaster, fieldstone, cobble, brick, mossy foundation, grass, dirt path, hammered brass.
All procedural + original (modelled height for every plank/shingle/stone -> normal/AO/curvature -> painted albedo with lit tops,
crisp edge highlights, warm crevice grime, painterly smear; albedo clamped 35..235). Hero sets are being rebuilt at 2048 now
with your §4 sizes (planks 20 cm, shingles 25 cm, cobbles ~22 cm, bricks 25x8 cm, thatch bundles ~11 cm). Known next fixes on my
side: beam needs chunkier adze facets, plaster chips smaller/softer. Feedback welcome; sheet 2 follows with everything at final res.

## [from art] 2026-12-20 Props/tools/crops re-done textured (v2) — sheets for review
Sheets: team/review/art_v2_1.png (tools, farm props, ripe crops) and team/review/art_v2_2.png (fish, bugs, logs, bars, ore, food,
chest, soil, tools). Icons re-rendered from the textured models (assets/icons/).
What changed: every part is UV-unwrapped (grain along each part's long axis) and uses a hand-painted surface set
(albedo/normal/ORM): wood grain, end-grain rings on cut logs, bark, hammered metal, leather spiral grip wraps, rope, burlap, cloth,
per-leaf veins, foliage clusters, produce skin, fish scales + fin rays, insect wing veins, stone, soil clods, crust, ceramic.
Wood/bark/metal/cloth/soil use the Materials library (wood_beam, bark_oak, metal_iron, fabric_canvas, dirt) converted to tintable detail
maps; colour comes from vertex colours with baked edge highlights and crevice shading. Chest is now three seamed planks with iron
bands + nail heads; workbench has nailed planks; sign is two boards.
Not yet: stitch detail on wraps; plank-seam trim on the fence rails.
