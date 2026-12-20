# tools/materials — Hearthvale stylised texture generator (Materials team)

Procedural, tileable, hand-painted-look PBR sets. Output and usage docs: `assets/textures/README.md`.

## Run
```
python3 tools/materials/build.py [group ...] [--only a,b] [--size 512]   # --size = quick preview into /tmp/mat_preview
tools/materials/build_each.sh [names...]     # one process per set (low memory on the shared box, OOM retry) + README
python3 tools/materials/readme.py            # regenerate assets/textures/README.md
source /home/claude/tools/bpyenv/bin/activate
python tools/materials/preview_blend.py OUT.png [--cell 300 --samples 12 --cols 4] assets/textures/<set>/<set>[:tile] ...
```
Use the system `python3` (numpy/scipy/Pillow) for generation; the bpy venv is only for Cycles previews.

## Files
| file | what |
|---|---|
| `texlib.py` | periodic noise/fbm/voronoi, wrapped edge distance, bevel profiles, height->OpenGL normal, cavity AO, curvature, colour ramps/HSV, painterly smear, `finish()` (edge highlight, crevice grime, painted top-light, grade), `neutral()` tint-ready, `save_set()` |
| `sets_wood.py` | planks (natural/painted, nails, knots, soft seams, top-edge highlight, wear), hewn beam (adze facets, checks), wood trim sheet |
| `sets_roof.py` | overlapping shingles (round clay, slate, wood shake, pointed) with moss option; thatch bundles |
| `sets_masonry.py` | plaster (trowel patches, cracks, chips revealing brick/wattle), fieldstone/cobble/foundation/flagstone (warped voronoi pillow stones), brick, wattle |
| `sets_ground.py` | painterly grass (rasterised blades + flowers), dirt/soil/forest floor (pebbles, leaves), sand ripples, stratified rock |
| `sets_misc.py` | hammered metals (+ patina, metal mask), rope, leather, woven fabrics/awnings/denim, knit, felt, corduroy, bark x5 species, leaf-cluster atlas, props trim sheet |
| `registry.py` | every set: generator + params, tile_m, size, post (neutral/grey), notes |
| `tres.py` | StandardMaterial3D preset writer |
| `preview_blend.py` | Cycles material-ball sheet (rounded cube + sphere, warm key light) |

## Method
Every element (plank, shingle, stone, brick, thread, dent) is modelled as a **height field** with real bevels; normal, AO and
curvature are derived from it, and the albedo is painted from per-element colour + value/hue jitter, then `finish()` adds the
Dreamlight treatment: lighter tops/edges, warm grime in crevices, soft brush smear, grade. All operations wrap, so every map tiles.
Why numpy instead of Cycles baking: on this 2-CPU shared box, baking 80 sets x 4 maps in Cycles would take many hours, and
wrapped numpy ops guarantee seamless tiling; Blender/Cycles is used for the material-ball previews.

## Known gaps
- No `wood_endgrain`, `paper`, glass sets yet. Sets are 1024 except hero sets (2048).
- CC0 photo sources (ambientCG/Poly Haven) were not reachable from this box when built; everything is original procedural work.
