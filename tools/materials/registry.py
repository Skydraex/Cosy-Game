"""Every texture set: name -> generator, metres per tile (tile_m), size, post-process, material hints.
Output: assets/textures/<name>/<name>_{albedo,normal,rough,ao,height}.png + <name>.json + <name>.tres.

Naming follows Lookdev's loader (src/lookdev/lookdev.gd MAT_TEXTURES). Sets Lookdev tints by the material colour
(plaster, roof_shingle_*, thatch, fabric_*, paper) are shipped NEUTRAL ("tint-ready"); every other set is full colour,
and coloured variants carry a descriptive suffix (plaster_pink, roof_terracotta, ...)."""
import sets_wood as W
import sets_roof as R
import sets_masonry as M
import sets_ground as G

REGISTRY = {}


def reg(name, fn, m, kw=None, n=1024, metallic=0.0, post=None, group="", notes="", tint=False, strips=None, alpha=False):
    REGISTRY[name] = dict(fn=fn, m=m, kw=kw or {}, n=n, metallic=metallic, post=post, group=group, notes=notes,
                          tint=tint, strips=strips, alpha=alpha)


HERO = 2048
# ---------------------------------------------------------------- 1. wood
reg("wood_planks", W.planks, 1.2, dict(wood="honey", seed=13), n=HERO, group="wood",
    notes="honey oak boards, 6 per tile (20 cm), seams horizontal (along U)")
for w, sd in (("light", 11), ("honey", 12), ("dark", 14), ("grey", 15)):
    reg(f"wood_planks_{w}", W.planks, 1.2, dict(wood=w, seed=sd), group="wood")
reg("wood_planks_painted", W.planks, 1.2, dict(wood="honey", paint="cream", seed=23), group="wood", tint=True,
    notes="cream paint, chipped edges - tint-ready (multiply by door/shutter colour)")
reg("wood_planks_teal", W.planks, 1.2, dict(wood="honey", paint="teal", seed=21), group="wood")
reg("wood_planks_rose", W.planks, 1.2, dict(wood="light", paint="rose", seed=22), group="wood")
reg("wood_planks_sage", W.planks, 1.2, dict(wood="dark", paint="sage", seed=24), group="wood")
reg("wood_beam", W.beam, 0.6, dict(wood="dark", seed=31), n=HERO, group="wood",
    notes="one hand-hewn timber face, grain along U; 0.6 m tile")
reg("wood_beam_walnut", W.beam, 0.6, dict(wood="walnut", seed=33), group="wood")
reg("wood_planks_tint", W.planks, 1.2, dict(wood="honey", seed=13), post="grey", group="wood", tint=True,
    notes="greyscale value version of wood_planks for recolouring")
reg("wood_beam_honey", W.beam, 0.6, dict(wood="honey", seed=32), group="wood")
reg("wood_trim", W.wood_trim, 2.0, n=2048, group="wood", notes="trim sheet, see strips",
    strips={"plank_wide": [0.75, 1.0], "beam": [0.625, 0.75], "moulding_round": [0.5, 0.625], "batten_honey": [0.4375, 0.5],
            "batten_dark": [0.375, 0.4375], "scallop_eave": [0.25, 0.375], "board_teal": [0.125, 0.25],
            "rope_twist": [0.0, 0.125]})

# ---------------------------------------------------------------- 2. roofs
reg("roof_shingle_clay", R.shingles, 1.75, dict(kind="terracotta", shape="round", seed=41), n=HERO, post="neutral",
    group="roof", tint=True, notes="round-tail clay tiles, 7 across (25 cm) - tint-ready")
reg("roof_shingle_slate", R.shingles, 1.75, dict(kind="slate", shape="slate", rows=9, cols=6, ext=0.3, seed=42),
    post="neutral", group="roof", tint=True)
reg("roof_shingle_wood", R.shingles, 1.75, dict(kind="shake", shape="shake", rows=7, cols=10, ext=0.3, seed=44),
    post="neutral", group="roof", tint=True)
reg("roof_terracotta", R.shingles, 1.75, dict(kind="terracotta", shape="round", seed=41), group="roof")
reg("roof_slate", R.shingles, 1.75, dict(kind="slate", shape="slate", rows=9, cols=6, ext=0.3, seed=42), group="roof")
reg("roof_mossy", R.shingles, 1.75, dict(kind="green", shape="round", seed=43, moss=0.25), group="roof")
reg("roof_shake", R.shingles, 1.75, dict(kind="shake", shape="shake", rows=7, cols=10, ext=0.3, seed=44), group="roof")
reg("roof_rose", R.shingles, 1.75, dict(kind="rose", shape="pointed", rows=8, cols=7, seed=45), group="roof")
reg("roof_teal", R.shingles, 1.75, dict(kind="teal", shape="round", seed=46, moss=0.0), group="roof")
reg("thatch", R.thatch, 1.5, dict(seed=47), n=HERO, post="neutral_soft", group="roof", tint=True,
    notes="bundled straw, 14 bundles per tile (~11 cm); tint-ready (warm)")
reg("thatch_straw", R.thatch, 1.5, dict(seed=47), group="roof")
reg("thatch_old", R.thatch, 1.5, dict(seed=48, tone="old"), group="roof")

# ---------------------------------------------------------------- 3. plaster / wattle
reg("plaster", M.plaster, 2.0, dict(color="white", seed=50, chips=0.0), n=HERO, post="neutral_soft",
    group="plaster", tint=True, notes="tint-ready warm white plaster: soft mottling, faint hairline cracks, no chips")
for i, c in enumerate(("cream", "white", "pink", "butter", "mint", "lavender", "peach", "blue")):
    reg(f"plaster_{c}", M.plaster, 2.0, dict(color=c, seed=51 + i, chips=0.0), group="plaster")
reg("plaster_patched", M.plaster, 2.0, dict(color="white", seed=60, chips=0.2, reveal="brick"), post="neutral_soft",
    group="plaster", tint=True, notes="tint-ready plaster with a few chips showing brick (use sparingly, e.g. old walls)")
reg("plaster_clean", M.plaster, 2.0, dict(color="white", seed=61, chips=0.0), post="neutral_soft", group="plaster",
    tint=True)
reg("wattle", M.wattle, 1.0, dict(seed=81), group="plaster")

# ---------------------------------------------------------------- 4. stone
reg("fieldstone", M.stones, 2.0, dict(seed=61, cells=(7, 4), aspect=(1.0, 0.55), bevel=40), n=HERO, group="stone",
    notes="mortared fieldstone wall, 28x50 cm stones")
reg("cobble", M.stones, 2.0, dict(seed=62, cells=(9, 9), aspect=(1.0, 1.0), jitter=0.7, mortar=6,
    bevel=36, mortar_col=("#9c8e80", "#ae9f8e"), grass_gaps=0.15,
    palette=["#b09a8a", "#c2a890", "#a89a8c", "#bba48e", "#b4a08c", "#b8a096"]), n=HERO, group="stone")
reg("stone_foundation", M.stones, 2.5, dict(seed=63, cells=(4, 3), aspect=(1.0, 0.6), jitter=0.6, mortar=7,
    bevel=60, top_moss=1.0, moss=0.6, mortar_col=("#857560", "#a8977c")), group="stone",
    notes="big mossy foundation stones")
reg("flagstone", M.stones, 2.5, dict(seed=64, cells=(5, 5), aspect=(1.0, 1.0), jitter=0.9, mortar=6,
    bevel=18, pillow=0.6, facet=0.12, mortar_col=("#5a6a3a", "#7f8f4a"), grass_gaps=0.9,
    palette=["#b9ab95", "#c7b8a0", "#aaa49a", "#bfae92"]), group="stone", notes="flat paving with grass joints")
reg("brick", M.brick, 1.0, dict(seed=71), n=HERO, group="stone", notes="running bond, 25 x 8 cm")
reg("brick_sand", M.brick, 1.0, dict(seed=72, palette=["#c9a272", "#d8b583", "#bf9468", "#e0c08e", "#b88a62"]),
    group="stone")

# ---------------------------------------------------------------- 5. ground (matched for splatting)
reg("grass", G.grass, 2.0, dict(seed=91, palette="meadow"), group="ground")
reg("grass_lush", G.grass, 2.0, dict(seed=92, palette="lush"), group="ground")
reg("grass_flowers", G.grass, 2.0, dict(seed=93, palette="meadow", flowers=1.0), group="ground")
reg("grass_dry", G.grass, 2.0, dict(seed=94, palette="dry"), group="ground")
reg("dirt_path", G.dirt, 2.0, dict(seed=101, kind="path"), group="ground")
reg("dirt", G.dirt, 2.0, dict(seed=102, kind="soil"), group="ground", notes="tilled/garden soil")
reg("forest_floor", G.dirt, 2.0, dict(seed=103, kind="forest"), group="ground")
reg("sand", G.sand, 2.0, dict(seed=111), group="ground")
reg("sand_wet", G.sand, 2.0, dict(seed=112, wet=True), group="ground")
reg("rock", G.rock, 3.0, dict(seed=121, tone="warm"), group="ground", notes="stratified cliff rock (use triplanar)")
reg("rock_cool", G.rock, 3.0, dict(seed=122, tone="cool"), group="ground")

for _n in ("rock", "rock_cool"):
    REGISTRY[_n]["triplanar"] = True

# ---------------------------------------------------------------- 6. metal, rope, leather, canvas
import sets_misc as X
reg("metal_iron", X.metal, 0.5, dict(kind="iron", seed=131), group="metal", metallic=1.0, notes="hammered wrought iron, rust in dents")
reg("metal_brass", X.metal, 0.5, dict(kind="brass", dents=14, patina=0.2, seed=132), group="metal", metallic=1.0, notes="hammered brass, verdigris in dents")
reg("metal_copper", X.metal, 0.5, dict(kind="copper", dents=14, patina=0.2, seed=133), group="metal", metallic=1.0)
reg("metal_gold", X.metal, 0.5, dict(kind="gold", dents=14, seed=134, patina=0.15), group="metal", metallic=1.0)
reg("metal_starsteel", X.metal, 0.5, dict(kind="starsteel", seed=135, patina=0.3), group="metal", metallic=1.0)
reg("rope", X.rope, 0.25, dict(seed=141), group="metal", notes="rope along U; V wraps once round the rope (UV v 0..1 = circumference)")
reg("leather", X.leather, 0.5, dict(seed=151, tone="brown"), group="metal")
reg("leather_tan", X.leather, 0.5, dict(seed=152, tone="tan"), group="metal")
reg("leather_dark", X.leather, 0.5, dict(seed=153, tone="dark"), group="metal")
reg("fabric_canvas", X.fabric, 0.5, dict(seed=161, kind="canvas", base="#efe6d6"), group="fabric", tint=True)
reg("fabric_burlap", X.fabric, 0.5, dict(seed=162, kind="burlap", base="#c9a874"), group="fabric")
reg("fabric_cotton", X.fabric, 0.25, dict(seed=163, kind="cotton", base="#f0eadf"), group="fabric", tint=True)
reg("fabric_awning_red", X.fabric, 1.0, dict(seed=164, kind="canvas", base="#f3e6cc", stripes=["#f3e6cc", "#d9534a"]),
    group="fabric", notes="awning stripes along V, 8 stripes per 1 m tile")
reg("fabric_awning_teal", X.fabric, 1.0, dict(seed=165, kind="canvas", base="#f3e6cc", stripes=["#f3e6cc", "#3e8e8a"]), group="fabric")
reg("fabric_awning_blue", X.fabric, 1.0, dict(seed=166, kind="canvas", base="#f3e6cc", stripes=["#f3e6cc", "#3e6fb6"]), group="fabric")
reg("fabric_awning_yellow", X.fabric, 1.0, dict(seed=167, kind="canvas", base="#f3e6cc", stripes=["#f3e6cc", "#e8b040"]), group="fabric")
# 7. character fabrics (tint-ready except denim); tile_m is for 1 UV unit = 1 m bodies
reg("fabric_knit", X.knit, 0.2, dict(seed=171), group="fabric", tint=True, notes="stockinette V-columns, 32 per tile (~6 mm)")
reg("fabric_knit_rib", X.knit, 0.2, dict(seed=176, rib=True), group="fabric", tint=True, notes="2x2 rib knit (cuffs, hems, beanies)")
reg("fabric_linen", X.fabric, 0.12, dict(seed=172, kind="linen", base="#efe7d8"), group="fabric", tint=True)
reg("fabric_denim", X.fabric, 0.12, dict(seed=173, kind="denim"), group="fabric")
reg("fabric_felt", X.felt, 0.2, dict(seed=174), group="fabric", tint=True)
reg("fabric_corduroy", X.corduroy, 0.15, dict(seed=175), group="fabric", tint=True)
# 8. bark + leaves
for i, sp in enumerate(("birch", "oak", "maple", "elder", "starwood")):
    reg(f"bark_{sp}", X.bark, 1.0, dict(species=sp, seed=201 + i), group="bark",
        notes="U around the trunk, V up the trunk" + ("; _emission.png = glowing veins" if sp == "starwood" else ""))
reg("leaves_atlas", X.leaf_atlas, 1.0, n=2048, group="bark", alpha=True,
    notes="4x2 RGBA leaf-cluster cards: row0 oak, maple, birch, elder; row1 starwood, blossom, generic, autumn")
# 9. props trim
reg("props_trim", X.props_trim, 1.0, n=2048, group="props", notes="trim sheet, see strips")
