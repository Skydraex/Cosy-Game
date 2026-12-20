# Hearthvale custom art (Art team)

Everything here is generated procedurally by the scripts in `tools/art/` (Blender 4.2 as a Python module).
Re-generate all of it with `tools/art/build_all.sh`, then `tools/godot.sh --headless --import`, then re-render icons
(see the bottom of this file). Don't hand-edit the .glb files; change the generator and rebuild.

## Style + technical conventions
- KayKit-compatible stylised low poly, softened per DESIGN v2-E: bevelled/rounded parts, curved and slightly bowed shapes,
  gentle vertical colour gradients.
- **Textured (DESIGN v4).** Every part is UV-unwrapped by the generator and uses a hand-painted tileable surface set from
  `assets/custom/textures/<surface>_{albedo,normal,orm}.png` (512 px, made by `tools/art/gen_textures.py`):
  wood (grain + knots), endgrain (rings + crack), bark, metal (hammered dimples + scratches), leather, rope, cloth, burlap,
  leaf (unit-mapped veins per leaf), foliage (leaf clusters), skin (produce), scales, fin (rays), stone, soil, paper, straw,
  crust, ceramic, shell, wing (veins), smooth. Grain/length runs along each part's principal axis (PCA-based mapping;
  cylindrical for round parts, planar-per-side for boxy ones).
- **Colour = vertex colour (COLOR_0) × texture.** The near-white albedo carries the painted value detail; the vertex colour
  carries the hue (palette in `hvlib.PAL`), a top-light gradient, **edge highlights on convex edges and shading in crevices**
  (curvature-baked), plus slight per-part variation. Godot multiplies COLOR_0 into albedo on import.
- Materials are shared per surface + finish: `hv_<surface>_<matte|metal|gloss>` and per colour for emissive
  `hv_<surface>_<shine|glow>_<colour>`. glTF: baseColorTexture + normalTexture + metallicRoughnessTexture (ORM).
  **Materials-library sets are adopted** for wood (wood_beam), bark (bark_oak), metal (metal_iron), cloth (fabric_canvas)
  and soil (dirt): `tools/art/adopt_library.py` converts their coloured albedo into a tintable luminance detail map and packs
  their AO/rough/metal into our ORM. Re-run it (then `build_all.sh`) when Materials updates those sets.
- **Axes**: +Y up, models **face -Z** (Godot forward). Origin at the base centre, resting on y = 0.
  Tools: origin at the grip, shaft along +Y, head pointing toward -X (same as KayKit `axe_1handed`).
- **Scale** (measured with Blender from the KayKit packs):
  - KayKit adventurer (`characters/Knight.glb`): 2.30 m to the top of the head (2.45 with helmet), hand slot ~0.65 m high
    in rest pose. Weapons in `character_items` are ~1.2-1.7 m long (chunky, oversized).
  - KayKit medieval hex pack is at **tile scale, not character scale**: `tree_single_A` 1.09 m tall, `rock_single_A` 0.3 m
    wide, `building_home_A` 0.93 m tall (the World/Environment teams scale those ~3x).
  - Furniture/restaurant packs are at character scale (`chair_A_wood` 1.26 m tall, `stew_bowl` 0.79 m wide).
  - Our models are at **character scale** (metres, KayKit adventurer = 2.3 m): tools 0.8-2.5 m long, ore rocks ~1.3 m wide,
    berry bush ~1.2 m, crops up to 0.7 m (carrot) / 1.15 m (tomato) / 1.95 m (corn), farm tile 2 m, fish 0.4-1.2 m,
    bugs 0.4-0.9 m wingspan (oversized to read), pickup items 0.3-0.75 m.
- Tri counts: props 100-2,500, crops 130-2,400, berry bush 4.5k (berry clusters), garden beds 1.7-2.5k.

## Files (all `.glb`)
| folder | files | notes |
|---|---|---|
| `tools/` | `axe, pickaxe, hoe, watering_can, fishing_rod, bug_net` × tiers `""` (worn), `_copper`, `_iron`, `_gold`, `_starsteel`; `hammer` | Tier looks: worn iron + burlap wrap; copper + orange wrap + gold rivet; grey-blue iron + blue wrap + steel studs; gold + purple wrap + filigree + ruby; starsteel violet with **glowing** edges, crystal gems and a floating star shard. Watering can: origin at the top handle, can hangs below. |
| `crops/` | `<crop>_stage0..3` and `<crop>_item` for carrot, tomato, potato, wheat, pumpkin, strawberry, corn, onion | stage0 sprout, 1 young, 2 growing (flowers / green fruit), 3 ripe with produce visible. Each stage has a small soil mound at its base. Items lie on the ground. |
| `farm/` | `soil_tilled`, `soil_watered`, `garden_plot`, `garden_bed`, `quality_bed`, `seed_bag`, `seed_<crop>` ×8, `fence`, `fence_gate`, `chest`, `scarecrow`, `lamp_post`, `workbench`, `sign` | see "Child nodes" and "Heights" below |
| `nodes/` | `ore_copper, ore_iron, ore_gold, ore_crystal, rock_stone, berry_bush, berry_bush_empty, mushroom_cluster, flower_patch, herb_patch, fiber_grass, stump` | Environment-art team owns final rocks/trees from v2 on; these remain usable. |
| `fish/` | `minnow, trout, bass, carp, salmon, koi, perch, catfish, sturgeon, moonfish, sunscale, bobber` | head toward -Z, belly at y = 0. moonfish/sunscale use `hv_shine` + glowing spots. |
| `fish/bait/` | `worm, cricket, glow_grub, star_lure, moonbait` | glow_grub emissive; star_lure gold with glowing crystal star; moonbait a jar of moonlight. |
| `bugs/` | `butterfly, beetle, dragonfly, ladybug, firefly, moth, jewel_beetle, starwing` | wings are separate meshes **`WingL` / `WingR`** |
| `items/` | `log, oak_log, maple_log, elder_log, starwood_log, maple_sap, plank, stone, copper_ore, iron_ore, gold_ore, crystal, starsteel_ore, copper_bar, iron_bar, gold_bar, starsteel_bar, fiber, mushroom, wild_berries, wildflower, sweet_herb, blueprint` | pickup size, resting on the ground. `blueprint` = rolled blueprint scroll (used for all `blueprint_room_*` ids). |
| `items/quest/` | story: `hearth_ember, mural_rubbing, star_chart, explorers_badge, grandmas_recipe_card, fathers_notebook, trade_road_map, wrens_lure, pressed_flower_book, valley_records, songbook_page, hearthkeeper_sash, festival_ribbon, moonpetal, sunrise_loaf, hearth_cake, starlight_tea, fishermans_stew`; events: `starstone_shard, stardust, elder_acorn, golden_scale, bottled_wisplight, rainbow_petal, rainbow_rose, sky_lantern, lantern_charm, prize_ribbon, glowcap, fairy_dust, silver_bell` | small keepsakes, mainly for icons (`gen_quest.py`) |
| `farm/` (placeables) | `hearth_lantern` (~1.8 m, child `Light`), `star_telescope` (~1.7 m, points toward -Z) | narrative placeables |
| `items/gems/` | `garnet, jade, amethyst, topaz, sapphire, starheart` | v7.3 mining gems (cut gem on matrix, jade cabochon, amethyst cluster, starheart glowing heart in a starsteel claw) |
| `items/finds/` | `bird_nest, amber, golden_acorn, maple_sugar, heartwood_knot, star_sap` | v7.3 woodcutting finds |
| `farm/` (chest tiers) | `chest, chest_sturdy, chest_ironbound, chest_grand, chest_starlight` | each has a `Lid` child; scale 1.0 → 1.4; bands iron → steel caps → gold + feet + gem → starsteel + glowing star |
| `farm/displays/` | `bug_terrarium, aquarium, gem_cabinet, curio_shelf` × (``, `_t2`, `_t3`) | 1.9 × 0.8 m, open front; display floor ~0.45–0.6 m; no glass panes (add in code) |
| `farm/decor/` | `painted_boat, star_globe` (child `Ring`), `hearth_brazier` (child `Flame`), `hearth_ledger` | v9 bundle rewards |
| `items/hearth_token` | coin (UI currency glyph) | icon only |
| `food/` | `grilled_fish, baked_potato, berry_pie, mushroom_soup, pumpkin_soup` | `veggie_stew` uses KayKit `restaurant/stew_bowl.gltf`. |

### Child nodes code can animate
- Bugs: `WingL`, `WingR` — origin on the wing hinge; flap by rotating around the **local Z axis** (body's long axis),
  e.g. `wing_r.rotation.z = sin(t*30)*0.9; wing_l.rotation.z = -wing_r.rotation.z`. (Beetles/ladybugs: the wing cases; open by
  ~0.6 rad.) WingL is on the creature's left (-X).
- `farm/fence_gate`: `Door` — hinge at x = -0.88; swing with `rotation.y` (±1.6 rad).
- `farm/chest`: `Lid` — hinge along the back top edge; open with `rotation.x = -1.2`.
- `farm/lamp_post`: `Light` — the emissive lantern glass (centre ~2.17 m up, 0.45 m toward -Z); put an OmniLight3D there.

### Heights / placement
- `soil_tilled` / `soil_watered`: 2 × 2 m tile, ridges top ~0.16 m. Place crops at **y + 0.12** on it.
- `garden_plot`: 1 tile (2 × 2 m) soil patch, soil surface at y = 0.12.
- `garden_bed` / `quality_bed`: 3 × 3 tiles (6 × 6 m) raised beds, soil surface at **y = 0.35**, tile centres at x,z ∈ {-2, 0, 2}.
- `fence`: 2 m long along X with posts exactly on x = ±1 (adjacent segments share posts). `fence_gate` same footprint.
- `seed_bag` (generic) is the held model when planting; `seed_<crop>` have a crop-coloured label.

## Icons
`assets/icons/<id>.png` — 128 × 128 transparent, 3/4 view, warm key + cool rim + fill, auto-framed.
Ids = every item in `src/gameplay/item_data.gd` **plus** every key in `tools/art/item_models.json` (item id → model res path;
the Gameplay table reads it at runtime). Seed icons show the seed packet with its crop. Render:
```
flock /tmp/hearthvale_godot.lock xvfb-run -a -s "-screen 0 1280x720x24" /home/claude/tools/godot --audio-driver Dummy \
  --path /home/claude/hearthvale --rendering-driver opengl3 --rendering-method gl_compatibility \
  -s res://tools/art/render_icons.gd -- [--only=id1,id2] [--sheet=/tmp/icons.png]
```
New item ids with no model in the json fall back to the item's own `model` field; ids with neither are listed as missing.

## Tools (`tools/art/`)
`gen_textures.py` (surface textures), `hvlib.py` (palette, surfaces/UVs/vertex colours, primitives: box/cyl/lathe/leaf/tube/rock…, Model assembly, GLB export + fix-up),
`gen_tools.py`, `gen_crops.py`, `gen_nodes.py`, `gen_farm.py`, `gen_fish.py`, `gen_bugs.py`, `gen_items.py`, `gen_quest.py`, `gen_collect.py`, `adopt_library.py`,
`preview.py` (Cycles contact sheet: `python tools/art/preview.py out.png [--fit] [--cols N] files…`),
`render_icons.gd`, `item_models.json`, `build_all.sh`.

## Known gaps
- Textures are our own 512 px procedural set until the Materials library lands; no unique per-object baked texture maps yet (detail comes from tiling textures + baked vertex colour).
- No LODs authored (Godot's importer generates LODs automatically).
- Ore/stone node rocks are faceted low poly (KayKit style) rather than the softer v2 look; Environment art owns their final form.
- Crops/foliage leaves are solid geometry (no alpha cards, no wind vertex colours); a wind shader can use vertex height.
