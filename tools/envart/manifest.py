"""Writes assets/custom/environment/MANIFEST.md from the GLBs present + the descriptions below.
python3 tools/envart/manifest.py"""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ENV = os.path.join(ROOT, "assets", "custom", "environment")

D = {
    # trees
    "birch": "Tier-1 tree: slim white-barked birch with dark marks, airy yellow-green clumps. 8.5 m. Children Body + Canopy.",
    "oak": "Tier-2 tree: broad, round, fluffy oak, thick trunk & root flare. 9.3 m, canopy Ø 9.5 m.",
    "maple": "Tier-3 tree: tall-round red/orange maple crown. 9.8 m.",
    "elder": "Tier-4 tree: huge gnarled ancient elder — three twisted trunk strands, buttress roots, moss, five cloud lobes. 16.3 m, Ø 16 m.",
    "starwood": "Tier-5 tree: twisting lavender trunk, glowing violet-blue canopy, hanging glowing star fruit (in Canopy). 10.7 m.",
    "blossom_tree": "Decorative pink cherry-blossom tree (plaza, gardens). 7 m.",
    "willow": "Decorative weeping willow with leaf curtains, for the lake/river banks. 7.8 m.",
    "fir": "Decorative fir with drooping leaf-card boughs (forest edges). 7.4 m, 2.0k tris.",
    "boulder_s": "Scenery boulder ~0.6 m (rock_cliff material: stone shader + rock texture, moss on top).",
    "boulder_m": "Scenery boulder cluster ~1.6 m.", "boulder_l": "Scenery boulder cluster ~3.5 m.",
    "cliff_a": "Modular cliff wall 8 × 6 m (chunky stepped strata, mossy top; back is meant to be buried in the slope).",
    "cliff_b": "Modular cliff wall 10 × 9 m.", "cliff_c": "Modular cliff wall 12 × 12 m.", "cliff_corner": "Cliff outer-corner stack, ~7 m.",
    "stone_steps": "Stone steps 3 m wide, 5 risers of 0.17 m (0.85 m rise over 1.8 m), low side walls.",
    "retaining_wall": "Fieldstone retaining wall 4 × 1.4 m with coping; tiles along X.", "low_wall": "Sit-on wall 3 × 0.5 m.",
    "plaza_kerb_arc": "3 m arc of kerb stones for a radius-12 plaza (repeat every 14.3°).", "plaza_kerb": "Straight 3 m kerb.",
    "grass_clump_l0": "Grass clump near LOD: 28 blades, 0.9 m footprint, UV.y = blade height 0..1 (World's grass shader). Child Grass.",
    "grass_clump_l1": "Grass clump mid LOD: 12 wider blades.", "grass_clump_l2": "Grass clump far LOD: 5 wide blades.",
    "grass_clump_tall": "Tall seeded grass tuft (0.6–0.95 m) for path edges and meadows.",
    "hearth_shrine": "The Great Hearth: stone fire ring under a shingled cap on three posts, 4.5 m wide, ~3.4 m tall. Child Flame.",
    "hearth_guard": "Planted stone ring round the Great Hearth: inner r 2.9 m, 0.55 m wall + coping + flowers, 0.9 m opening on -Z; child HearthGuard-colonly = 1.6 m collision ring (full circle).",
    "border_bed_warm": "Edge planting bed 2 × 0.9 m, 0.35/0.42 m stone kerbs, yellow/orange/white flowers; tiles along X.",
    "border_bed_warm_arc": "Same, 2 m arc for a radius-12 m plaza edge.", "border_bed_cool": "Edge planting bed, blue/white/pink/purple flowers.",
    "border_bed_cool_arc": "Same, 2 m arc for r 12 m.",
    "home_gate": "The Hearth Gate (home-plot entrance): fieldstone piers, curved oak arch, timber-framed gatehouse with a front gable; clear opening 4.0 × 5.4 m, ~10.6 m to ridge, wing walls to ±8 m. Children Body, Lantern (4 globes).",
    "lantern_row": "8 m run of 5 globe lamps on a wrought-iron rail between two iron posts (x = ±4, 4.4 m). Children Body, Lantern.",
    "wall_lantern": "Globe lamp on a wrought-iron scroll bracket: root at origin, arm to -Z; mount at 2.6–3.3 m. Child Lantern.",
    "scenery_blossom": "SCENERY landmark blossom tree, ~13 m, 6.5k tris.",
    "fountain_grand": "HERO plaza fountain (owner P15): 3 tiers, 6.3 m tall, basin Ø 8.6 m with sit-height coping, apron Ø 10.5 m. Children Body, Water (hide = dry state), Flowers. 25k tris.",
    "mirror_standing": "Full-length standing mirror 1.0×2.15 m, glass faces -Z; material `mirror` -> Lookdev mirror shader.",
    "station_sign": "Carved hanging station sign, 3.1 m post, board centre (0.62, 2.05, 0), icon roundel Ø 0.56 m on ±Z (child `Icon`). No text.",
    "scenery_broadleaf_a": "SCENERY landmark broadleaf (oak leaf), ~16 m, chunky canopy, thick rooted trunk, 9k tris.",
    "scenery_broadleaf_b": "SCENERY landmark broadleaf, tall oval, ~19 m, 10k tris.",
    "scenery_broadleaf_c": "SCENERY landmark light-leaf tree with pale trunk, ~14 m, 7.5k tris.",
    "scenery_autumn": "SCENERY landmark autumn tree, ~16.5 m, 9k tris.",
    "scenery_fir": "SCENERY tall narrow fir, 21 m × 6 m, 2.2k tris: the mass forest tree.",
    # rocks
    "stone": "Mining t1: chunky mossy boulder cluster -> stone.",
    "copper": "Mining t1: warm rock with copper veins and nuggets.",
    "iron": "Mining t2: blue-grey rock with silvery iron chunks and rust streaks.",
    "gold": "Mining t3: tan rock with shiny gold nuggets and veins.",
    "crystal": "Mining t4: lavender rock with glowing cyan + pink crystals.",
    "starstone": "Mining t5: indigo rock with glowing violet star crystals and star flecks.",
    # buildings
    "cottage_rose": "Home: pink plaster timber-frame cottage, rose roof, green door, flower boxes. 8.8×7.5 m, 8.9 m tall.",
    "cottage_thatch": "Home: yellow cottage with thick rounded thatch roof, round windows. (also good as forest cabin)",
    "cottage_tall": "Home: two-storey jettied cottage, stone quoins, teal roof.",
    "cottage_stone": "Home: stone-studded cottage with blue roof, round windows.",
    "cottage_round": "Home: round cottage with a witch-hat thatch roof and dormer.",
    "bakery": "Maple's bakery: pink plaster, terracotta roof, gable front, striped shop awning, brick bread-oven dome at the back, bread sign.",
    "tavern": "Marigold's tavern: two storeys, plum roof, porch canopy, mug sign, barrels. 14×11 m incl. porch.",
    "general_store": "Fennick's market hall: open stone arcade with stock, blue timber hall above, bell cupola, coin sign.",
    "blacksmith": "Brann's smithy: stone, slate roof, open forge lean-to on -X with glowing hearth, anvil, quench barrel.",
    "tailor": "Posy's house: tall jettied, bay shop window with dress form and striped awning, needle sign.",
    "florist": "Juniper's flower shop: green plaster, plum roof, greenhouse on -X, tiered plant stand, climbing roses.",
    "carpenter": "Rowan's workshop: clapboard barn, open double doors, log pile (+X), plank stack, sawhorse, saw sign.",
    "library": "Orrin's library + observatory tower (+X) with brass-ribbed dome, telescope and star finial. 12 m.",
    "fishing_hut": "Barnaby's fishing hut on stilts + 9 m pier towards -Z over the water (floor +0.5, posts to y=-2.5), nets, buoy, lantern.",
    "windmill": "Windmill: stone base, plaster tower, rose witch-hat roof. Child 'Blades' (origin at hub) spins around local Z.",
    "well": "Village well: cobbled ring, water, crank, rope & bucket, little teal shingle roof.",
    "lamp_post": "Curly iron lamp post with hanging lantern. Child 'Lantern' — put an OmniLight there (~(0.95, 2.6, 0)).",
    "notice_board": "Notice board with pinned papers, tiny rose roof and a lantern.",
    "market_stall": "Shop stall (Layout.SHOP): striped red/cream awning with scalloped valance, baskets of produce, coin sign. Customers at -Z.",
    "wardrobe_booth": "Tailor's changing booth (Layout.WARDROBE): purple curtains, teal/cream striped tent roof, mirror, dress form, fabric bolts.",
    "bridge": "Arched wooden footbridge: spans local X -6.5..6.5, 3 m deck, railings, lanterns, mossy stone abutments.",
    # decor
    "fence": "2 m crooked wooden fence section (posts at x=±1).", "fence_post": "Single rounded fence post.",
    "fence_gate": "2 m garden gate; child 'Gate' pivots at x=-0.88 (rotate around Y).",
    "fence_picket": "2 m white picket fence with rounded pickets.", "hedge": "2 m soft hedge section (foliage shader).",
    "flowers_pink": "Ground flower cluster (pink/white).", "flowers_yellow": "Ground flower cluster (yellow/orange).",
    "flowers_blue": "Ground flower cluster (blue/purple).", "flowers_white": "Ground daisy cluster.",
    "flowers_wild": "Wide mixed wildflower patch.", "flowers_tulips": "Tulip clump.", "grass_tuft": "Grass tuft.",
    "reeds": "Cattails & reeds for water edges (base sinks 0.2 m).", "lily_pads": "Lily pads with a pink water lily (float at water level).",
    "bush_round": "Round bush.", "bush_small": "Small bush.", "bush_flowering": "Flowering bush (pink/white).",
    "bush_hydrangea": "Hydrangea bush (blue/purple).",
    "mushrooms_red": "Red spotted mushroom cluster.", "mushrooms_brown": "Brown mushroom cluster.",
    "mushrooms_glow": "Glowing violet mushrooms (night / secret spots).",
    "ivy_wall": "Ivy patch for walls (hugs a wall facing -Z, 1.5×2.3 m).",
    "flower_bed": "2×1 m stone-edged flower bed.", "planter": "Wooden planter box with flowers.",
    "flower_pot": "Clay pot with pink flowers.", "flower_pot_yellow": "Clay pot with yellow flowers.",
    "garden_arch": "Rose-covered white garden arch (walk through along Z).",
    "barrel": "Barrel.", "barrel_water": "Open rain barrel with water.", "crate": "Crate.", "crate_stack": "Three stacked crates.",
    "crate_produce": "Crate of apples.", "sack": "Grain sack.", "sack_pile": "Pile of three sacks.", "basket_apples": "Basket of apples.",
    "bucket": "Wooden bucket with water.", "trough": "Water trough.",
    "lantern": "Hanging lantern (child 'Lantern', hang point at top).", "lantern_post": "Short wooden post with a hanging lantern.",
    "bunting": "6 m string of pennant flags between two poles (child 'Flags').", "bench": "Wooden bench with curly iron legs (sit facing -Z).",
    "signpost": "Direction signpost with three arrow boards.", "cart": "Hand cart loaded with pumpkins and a sack.",
    "pumpkin": "Pumpkin.", "pumpkin_pile": "Pile of pumpkins with hay.", "hay_bale": "Square hay bale.", "hay_round": "Round hay bale.",
    "log_pile": "Stacked log pile.", "rock_small": "Small rock.", "rock_cluster": "Rock cluster.", "pebbles": "Scattered pebbles.",
    "stepping_stones": "Five stepping stones (path/garden/stream), along Z.", "picnic_table": "Picnic table with checked cloth.",
    "swing": "Playground swing for Pip; child 'Seat' pivots at the top bar (rotate around X).", "mailbox": "Blue mailbox with red flag.",
    "birdhouse": "Birdhouse on a pole.",
    "picnic_blanket": "Checked picnic blanket with basket.", "sawhorse": "Sawhorse with a log.", "patio_table": "Round patio table with a flower pot.",
    "stool": "Wooden stool.", "string_lights": "6 m string of warm glowing bulbs between two poles (child 'Bulbs').",
    "fountain": "Plaza centrepiece: tiered cream-stone fountain with gold trim, water bowls (water shader), spout jet, splash rings, lily pads.",
    "topiary_ball": "Clipped topiary ball in a stone planter (leaf cards).", "topiary_double": "Two-ball topiary on a stem in a stone planter.",
    "topiary_cone": "Cone topiary in a stone planter.", "lamp_globe": "Wrought-iron plaza lamp with a glowing globe (child 'Lantern': add an OmniLight).",
    "raised_bed": "2.4x1.2 m raised flower bed with coping stones; pink/purple/white clusters.", "raised_bed_warm": "Raised bed, yellow/orange/red clusters.",
    "iron_railing": "2 m wrought-iron railing between stone posts with ball finials (tiles along X).", "urn_planter": "Stone urn planter with flowers and trailing ivy.",
    "stone_bollard": "Stone bollard with ball top and a moss patch.",
    "waystone": "Main-quest waystone: tall mossy standing stone with a glowing star rune.",
    "hearth_shrine": "Hearth shrine: stone ring with an eternal flame (child 'Flame') and three lantern posts.",
    "ruin_arch": "Crumbling mossy stone arch with ivy (starfall ruin / sunken garden). 3 m opening along Z.",
    "hollow_oak": "Huge hollow oak stump you can walk into (secret_hollow_oak); opening faces -Z, glowing mushrooms inside.",
}

SECTIONS = [("trees", "Trees (gatherable species + decorative). `<species>_stump` = cut stump; `<species>_fallen` = trunk lying along +X from the origin (cut end at origin)."),
            ("rocks", "Rocks & ore nodes. `<type>_depleted` = low rubble left after mining."),
            ("buildings", "Village buildings & landmarks (origin base centre, door/front faces -Z, real scale; KayKit Knight ≈ 2.4 m, doors 3 m)."),
            ("decor", "Decor props (origin base centre, front -Z).")]


def desc(name):
    if name in D:
        return D[name]
    for suf, text in (("_stump", "cut stump of the %s tree (log-end rings on top)."), ("_fallen", "fallen %s trunk lying along +X (for the topple)."),
                      ("_depleted", "mined-out %s rubble.")):
        if name.endswith(suf):
            return text % name[: -len(suf)]
    return "(undocumented)"


lines = ["# Environment art manifest (lookdev team)", "",
         "All files are `.glb`, +Y up, metres. Generated by `tools/envart/gen_*.py` (Blender bpy 4.2); re-run them to rebuild.",
         "Shading: call `Lookdev.apply(node)` after instancing (see `src/lookdev/README.md`). Every mesh has a vertex-colour",
         "channel `COLOR_0` (painted per-part tint + ground AO) that Lookdev multiplies in. Child nodes: `Body` (main), plus",
         "`Canopy`/`Leaves`/`Bush`/`Hedge`/`Flowers`/`Grass`/`Reeds` (foliage), and named moving parts listed below.", ""]
for sub, title in SECTIONS:
    lines.append("## %s" % sub)
    lines.append(title)
    lines.append("")
    d = os.path.join(ENV, sub)
    for f in sorted(os.listdir(d)) if os.path.isdir(d) else []:
        if f.endswith(".glb"):
            lines.append("- `%s/%s` — %s" % (sub, f, desc(f[:-4])))
    lines.append("")
open(os.path.join(ENV, "MANIFEST.md"), "w").write("\n".join(lines))
print("manifest written,", sum(1 for l in lines if l.startswith("- ")), "files")
