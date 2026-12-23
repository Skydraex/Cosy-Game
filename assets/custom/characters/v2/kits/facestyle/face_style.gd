extends RefCounted
## Hearthvale face customisation layer (owner: facecustom). See README.md in this folder.
##
##   appearance.face = FaceStyle.sanitize(appearance.get("face", {}))   # defaults fill old saves
##   FaceStyle.apply(character_root, appearance)                       # after the parts are attached/tinted
##
## Works on any v2 head (today's body/<build>.glb Body_Head and the eye/face kit's Head + lids + overlays): it finds the
## head meshes by name, builds a face-space UV2 + eye-shape blend shapes ONCE per source mesh (cached, shared), and gives the
## skin / lips / iris / brows / lashes / liner surfaces the facestyle shaders. All makeup is procedural in face space.

const SKIN_SHADER := preload("res://assets/custom/characters/v2/kits/facestyle/face_skin.gdshader")
const SKIN_DS_SHADER := preload("res://assets/custom/characters/v2/kits/facestyle/face_skin_ds.gdshader")
const LIPS_SHADER := preload("res://assets/custom/characters/v2/kits/facestyle/face_lips.gdshader")
const IRIS_SHADER := preload("res://assets/custom/characters/v2/kits/facestyle/face_iris.gdshader")
const BROW_SHADER := preload("res://assets/custom/characters/v2/kits/facestyle/face_brow.gdshader")
const LASH_SHADER := preload("res://assets/custom/characters/v2/kits/facestyle/face_lash.gdshader")
const HIDDEN_SHADER := preload("res://assets/custom/characters/v2/kits/facestyle/face_hidden.gdshader")
const SCLERA_SHADER := preload("res://assets/custom/characters/v2/kits/facestyle/face_sclera.gdshader")
const KIT_IRIS_SHADER_PATH := "res://assets/custom/characters/v2/kits/eyes/kit_iris.gdshader"
const HAIR2_SHADER := preload("res://assets/custom/characters/v2/kits/facestyle/face_hair2.gdshader")
const IRIS_MASK := "res://assets/custom/characters/v2/kits/eyes/textures/iris_mask.png"
const KIT_LIPS_TEX := "res://assets/custom/characters/v2/kits/face/textures/lips.png"
const EYE_X := 0.0465          # face-space eye centre |x| (the eye/face kit's soft build)
const VERSION := 1

# ------------------------------------------------------------------ data
const DEFAULTS := {
	"v": VERSION, "preset": "",
	"eye_shape": "almond", "eye_size": 0.0, "eye_color2": "", "pupil": 0.5, "pupil_style": "round", "sparkle": 0.85,
	"brow": "soft_arch", "brow_color": "", "brow_opacity": 0.9, "brow_thick": 0.5,
	"lashes": "natural", "lash_color": "",
	"liner": "classic", "liner_color": "#4a2e22", "liner_thick": 0.5,
	"shadow": "none", "shadow_color": "#c98a8e", "shadow_color2": "#f0cca8", "shadow_amt": 0.7, "shimmer": 0.0,
	"lip_color": "#d8647e", "lip_amt": 0.0, "lip_gloss": 0.35, "lip_style": "full",
	"blush": "apples", "blush_color": "", "blush_amt": 0.6,
	"freckles": "none", "freckle_amt": 0.6, "freckle_color": "",
	"mark": "none", "paint": "none", "paint_color": "#f2a6c0",
	"face_shape": "oval", "nose": "button", "mouth": "full", "expression": "gentle",
	"hair_pattern": "none", "hair_color2": "#e8c473", "hair_blend": 0.6,
	"stubble": "none", "stubble_amt": 0.6, "stubble_color": "",      # facial-hair shadow (Face Artist, SPEC v25); "" colour = hair darkened
	"child_makeup": false,      # true once the player edits makeup on a child body (otherwise child looks stay makeup-free)
}
## AD round 65: a child look has no makeup at all and a soft natural face. Applied on every child path (default, presets,
## randomise, villager children) unless the player edits makeup on the child body themselves (child_makeup = true).
const CHILD_FACE := {
	"shadow": "none", "shadow_amt": 0.0, "shimmer": 0.0, "liner": "none", "liner_thick": 0.0,
	"lip_amt": 0.0, "lip_gloss": 0.15, "lip_style": "full", "paint": "none", "mark": "none",
	"blush": "apples", "blush_color": "", "blush_amt": 0.3, "expression": "gentle", "stubble": "none",
}
## Face keys edited on the Makeup tab (editing one on a child body sets child_makeup).
const MAKEUP_KEYS := ["shadow", "shadow_amt", "shimmer", "shadow_color", "shadow_color2", "liner", "liner_thick", "liner_color",
	"lip_amt", "lip_gloss", "lip_style", "lip_color", "paint", "paint_color", "blush", "blush_color", "blush_amt"]
## Upper-lid cover of the iris (fraction of its height) the layer holds every face to: adults / children (AD round 65).
const LID_COVER := {"lo": 0.20, "hi": 0.30, "child_lo": 0.20, "child_hi": 0.25}   # AD round 67 (was 25-33 % in round 65)
## AD round 67, child: lower lid ~1 mm lower (fc_low_lid) and the eye slightly larger (eye_size offset).
const CHILD_EYE := {"fc_low_lid": 1.0, "eye_size": 0.3}
## Colour keys that may be "" (= automatic: derived from skin / hair / liner).
const AUTO_COLOURS := ["eye_color2", "brow_color", "lash_color", "blush_color", "freckle_color", "stubble_color"]
## Slider ranges (everything else 0..1).
const RANGES := {"eye_size": [-1.0, 1.0]}

const OPTIONS := {
	"eye_shape": [["doe", "Doe"], ["almond", "Almond"], ["upturned", "Upturned"], ["downturned", "Gentle"], ["hooded", "Hooded"],
		["monolid", "Monolid"], ["sleepy", "Sleepy"], ["wide", "Wide & Bright"]],
	"pupil_style": [["round", "Round"], ["heart", "Heart"], ["star", "Star"], ["flower", "Flower"], ["slit", "Cat"]],
	"brow": [["soft_arch", "Soft Arch"], ["straight", "Straight"], ["high_arch", "High Arch"], ["bushy", "Bushy"], ["thin", "Thin"],
		["rounded", "Rounded"], ["feathered", "Feathered"], ["angled", "Angled"], ["short", "Short"], ["tapered", "Tapered"],
		["natural_full", "Natural Full"], ["slit", "Slit"]],
	"lashes": [["natural", "Natural"], ["wispy", "Wispy"], ["doll", "Doll"], ["winged", "Winged"], ["bold", "Bold"],
		["clumped", "Clumped"], ["bottom", "Bottom-heavy"], ["none", "None"]],
	"liner": [["none", "None"], ["tight", "Tightline"], ["classic", "Classic"], ["soft_wing", "Soft Wing"], ["cat", "Cat Eye"], ["puppy", "Puppy"]],
	"shadow": [["none", "None"], ["soft", "Soft Wash"], ["smoky", "Smoky"], ["cut_crease", "Cut Crease"], ["halo", "Halo"],
		["outer_v", "Outer V"], ["lower", "Lower Smudge"], ["gradient", "Gradient"]],
	"lip_style": [["full", "Full"], ["blotted", "Blotted"], ["ombre", "Ombré"], ["lined", "Lined"]],
	"blush": [["none", "None"], ["apples", "Apples"], ["draped", "Draped"], ["sunkissed", "Sun-kissed"], ["low", "Soft Low"]],
	"freckles": [["none", "None"], ["nose", "Nose"], ["cheeks", "Cheeks"], ["full", "Full Face"], ["sparse", "Sparse"]],
	"mark": [["none", "None"], ["lip_l", "Lip Left"], ["lip_r", "Lip Right"], ["cheek", "Cheek"], ["under_eye", "Under Eye"],
		["chin", "Chin"], ["temple", "Temple"], ["jaw", "Jaw"]],
	"paint": [["none", "None"], ["hearts", "Hearts"], ["stars", "Stars"], ["whiskers", "Whiskers"], ["flower", "Flower"],
		["sparkle", "Sparkle"], ["freckle_stars", "Star Freckles"]],
	"expression": [["gentle", "Gentle Smile"], ["cheerful", "Cheerful"], ["sleepy", "Sleepy-Content"]],
	"stubble": [["none", "None"], ["light", "Light Stubble"], ["shadow", "Beard Shadow"], ["full", "Full Stubble"]],
	"hair_pattern": [["none", "One Colour"], ["ombre", "Ombré Tips"], ["roots", "Dark Roots"]],
	# shape-key families authored by the eye/face kit (shown in the creator only when the head has them)
	"face_shape": [["oval", "Oval"], ["round", "Round"], ["heart", "Heart"], ["soft_square", "Soft Square"], ["long_soft", "Long"],
		["wide_cheek", "Wide Cheeks"], ["pointed_soft", "Soft Point"], ["full", "Full"]],
	"nose": [["button", "Button"], ["upturned", "Upturned"], ["soft_straight", "Straight"], ["small_round", "Small Round"],
		["wide_soft", "Wide Soft"], ["broad_flat", "Broad"], ["narrow", "Narrow"], ["soft_aquiline", "Aquiline"]],
	"mouth": [["full", "Full"], ["heart", "Heart"], ["wide_smile", "Wide Smile"], ["bow", "Bow"], ["round", "Round"],
		["pouty", "Pouty"], ["thin", "Thin"], ["wide_full", "Wide Full"]],
}
## Shape-key family prefix for the kit-authored option keys (fs_oval, ns_button, ms_full, ...).
const SK_FAMILIES := {"face_shape": "fs_", "nose": "ns_", "mouth": "ms_"}

## Eye-shape presets -> runtime blend-shape weights (keys generated by _prepare unless the head already has them).
const EYE_KEYS := ["es_round", "es_up", "es_down", "es_hooded", "es_mono", "es_wide", "eye_size", "fc_low_lid"]
const EYE_SHAPES := {
	"almond": {}, "doe": {"es_round": 1.0}, "upturned": {"es_up": 1.0}, "downturned": {"es_down": 1.0},
	"hooded": {"es_hooded": 1.0}, "monolid": {"es_mono": 1.0}, "sleepy": {"es_hooded": 0.55, "es_down": 0.45},
	"wide": {"es_wide": 1.0, "es_round": 0.45},
}
const EXPRESSIONS := {"gentle": {"soft_smile": 0.6}, "cheerful": {"smile": 0.65}, "sleepy": {"soft_smile": 0.5, "es_hooded": 0.35}}

const LASHES := {   # face_lash.gdshader uniforms per style; "lower" = lower-lash length (0 = none)
	"natural": {"density": 22.0, "len_in": 0.45, "len_mid": 0.62, "len_out": 0.82, "tilt": 0.10, "curl": 0.15, "strand_w": 0.38, "jitter": 0.30, "amount": 1.0, "lower": 0.35},
	"wispy": {"density": 18.0, "len_in": 0.40, "len_mid": 0.75, "len_out": 0.95, "tilt": 0.14, "curl": 0.18, "strand_w": 0.30, "jitter": 0.85, "amount": 1.0, "lower": 0.30},
	"doll": {"density": 26.0, "len_in": 0.70, "len_mid": 1.00, "len_out": 0.82, "tilt": 0.02, "curl": 0.26, "strand_w": 0.42, "jitter": 0.25, "amount": 1.0, "lower": 0.60},
	"winged": {"density": 24.0, "len_in": 0.32, "len_mid": 0.60, "len_out": 1.00, "tilt": 0.26, "curl": 0.20, "strand_w": 0.40, "jitter": 0.30, "amount": 1.0, "lower": 0.30},
	"bold": {"density": 30.0, "len_in": 0.60, "len_mid": 0.86, "len_out": 1.00, "tilt": 0.12, "curl": 0.20, "strand_w": 0.55, "jitter": 0.25, "amount": 1.0, "lower": 0.50},
	"clumped": {"density": 12.0, "len_in": 0.55, "len_mid": 0.80, "len_out": 0.95, "tilt": 0.12, "curl": 0.18, "strand_w": 0.70, "jitter": 0.50, "amount": 1.0, "lower": 0.40},
	"bottom": {"density": 20.0, "len_in": 0.45, "len_mid": 0.55, "len_out": 0.70, "tilt": 0.10, "curl": 0.14, "strand_w": 0.40, "jitter": 0.30, "amount": 1.0, "lower": 1.00},
	"none": {"density": 20.0, "len_in": 0.3, "len_mid": 0.3, "len_out": 0.3, "tilt": 0.1, "curl": 0.1, "strand_w": 0.3, "jitter": 0.3, "amount": 0.0, "lower": 0.0},
}
const LINER_W := {"none": [0.06, 0.25, 0.0], "tight": [0.12, 0.45, 0.1], "classic": [0.22, 0.70, 0.6], "soft_wing": [0.26, 0.80, 1.0],
	"cat": [0.30, 0.95, 1.2], "puppy": [0.24, 0.80, 0.9]}   # [body strip, kit strip, flare]
const MARKS := {"lip_l": Vector2(0.017, -0.071), "lip_r": Vector2(-0.017, -0.071), "cheek": Vector2(0.050, -0.047),
	"under_eye": Vector2(0.060, -0.024), "chin": Vector2(-0.012, -0.122), "temple": Vector2(0.084, 0.012), "jaw": Vector2(0.066, -0.104)}

# ------------------------------------------------------------------ palettes (all hex; albedo stays inside sRGB 35..250)
## 30 realistic (Fitzpatrick I-VI x warm / rose / neutral / olive / golden) + 10 fantasy.
const SKIN_TONES := [
	["#f9e3d8", "Porcelain"], ["#f7d8cc", "Rose Ivory"], ["#f3d6b8", "Warm Ivory"], ["#eed8c6", "Fair"], ["#e6d2ac", "Olive Fair"],
	["#efbb92", "Peach Cream"], ["#f4d2b9", "Light Rose"], ["#f2cca8", "Light Warm"], ["#ebc9ae", "Light"], ["#e6c8a0", "Light Olive"], ["#f0c4aa", "Peach"],
	["#e8b994", "Medium Warm"], ["#e2b08f", "Medium Rose"], ["#ddb08a", "Medium"], ["#d3ae84", "Medium Olive"], ["#e5ac80", "Golden"],
	["#cf9a6e", "Tan"], ["#c99470", "Rose Tan"], ["#c08b62", "Warm Tan"], ["#c0946c", "Olive Tan"], ["#c98a58", "Honey"],
	["#a87048", "Bronze"], ["#9e6a4e", "Deep Rose"], ["#94603f", "Chestnut"], ["#8e6845", "Deep Olive"], ["#a0623a", "Amber"],
	["#7a4a30", "Cocoa"], ["#6e4232", "Mahogany"], ["#5e3826", "Espresso"], ["#4e2e20", "Ebony"], ["#44291c", "Umber"],
]
const SKIN_FANTASY := [
	["#c9b6e4", "Lavender"], ["#bfe3c8", "Mint"], ["#b9d6ee", "Sky"], ["#f3c58e", "Peach Gold"], ["#f2b2c4", "Rose"],
	["#8fcfc6", "Sea Glass"], ["#b3a6c9", "Lilac"], ["#dde0f5", "Starlight"], ["#a9c08a", "Moss"], ["#f0a08c", "Coral"],
]
const EYE_COLOURS := [
	["#3a2216", "Espresso"], ["#4e2e1a", "Dark Brown"], ["#6b4024", "Chestnut"], ["#7a4a26", "Warm Brown"], ["#8c5a2e", "Cinnamon"],
	["#5a3a2a", "Cool Brown"], ["#7c6a2e", "Hazel"], ["#8a7a3a", "Gold Hazel"], ["#6e6a34", "Green Hazel"], ["#3f8a4e", "Green"],
	["#5fa05a", "Leaf"], ["#2f7a5e", "Emerald"], ["#7aa04a", "Olive Green"], ["#3d72b8", "Blue"], ["#5c8ed0", "Cornflower"],
	["#2f5a9a", "Deep Blue"], ["#7ab0e0", "Sky Blue"], ["#6e7e94", "Grey"], ["#8a96a6", "Silver"], ["#b8701e", "Amber"],
	["#c98a2a", "Honey"], ["#7a5ab8", "Violet"], ["#2e8b8b", "Teal"], ["#c07a6a", "Rose Gold"],
]
const LIP_COLOURS := [
	["#d79a8a", "Nude Pink"], ["#c98472", "Nude Rose"], ["#b87462", "Nude Clay"], ["#a2604e", "Nude Mocha"], ["#8c4e40", "Nude Cocoa"],
	["#6e3a30", "Nude Espresso"], ["#e88aa0", "Bubblegum"], ["#f2a0b8", "Petal"], ["#d8647e", "Rosebud"], ["#f08070", "Coral"],
	["#e8907a", "Peach"], ["#d03a3a", "Poppy Red"], ["#b82e3a", "Cherry"], ["#e04a4a", "Tomato"], ["#9e3f5e", "Berry"],
	["#a84a6a", "Raspberry"], ["#7a3a5a", "Plum"], ["#6a3050", "Fig"], ["#8a5040", "Cinnamon"], ["#7a4636", "Chocolate"],
	["#8a6ad0", "Lilac"], ["#4aa0c0", "Lagoon"], ["#f0b0d0", "Fairy Floss"], ["#c0a0f0", "Lavender"],
]
const BLUSH_COLOURS := [
	["#e8898a", "Rose"], ["#f2a0a0", "Pink"], ["#f0a48c", "Peach"], ["#e07a70", "Coral"], ["#d8707e", "Rosebud"], ["#c9605e", "Terracotta"],
	["#b85a6a", "Berry"], ["#9e3f4e", "Deep Berry"], ["#e59ab0", "Candy"], ["#f2b48c", "Apricot"], ["#c97a8e", "Mauve"], ["#d6909a", "Dusty Rose"],
]
const LINER_COLOURS := [["#4a2e22", "Dark Brown"], ["#2b1d1c", "Soft Black"], ["#7a5238", "Brown"], ["#2e3a5e", "Navy"], ["#5e3a5e", "Plum"],
	["#2e6a6a", "Teal"], ["#3a5a3a", "Forest"], ["#c9a24e", "Gold"], ["#f3ece4", "White"]]
const SHADOW_COLOURS := [
	["#c98a8e", "Rose"], ["#d8a0a0", "Blush"], ["#f0b080", "Apricot"], ["#e0c090", "Champagne"], ["#c9a24e", "Gold"],
	["#b88a6a", "Bronze"], ["#8e6a5a", "Taupe"], ["#5a4a4a", "Smoky Brown"], ["#4a4a5e", "Charcoal"], ["#8a4a5a", "Berry"],
	["#e8a0c0", "Pink"], ["#a07ab8", "Lilac"], ["#7a5aa8", "Violet"], ["#6a8ac0", "Periwinkle"], ["#5a9a9a", "Teal"], ["#7aa06a", "Sage"],
]
## 48 hair colours: naturals, pastels, vivids.
const HAIR_COLOURS := [
	["#2a2321", "Black"], ["#3a2a24", "Soft Black"], ["#4b3024", "Dark Brown"], ["#5e3a26", "Chestnut"], ["#7a4a2c", "Brown"],
	["#8e5a34", "Hazelnut"], ["#a06a40", "Caramel"], ["#b88250", "Toffee"], ["#c89a62", "Honey"], ["#d8b070", "Dark Blonde"],
	["#e8c473", "Golden Blonde"], ["#f0d898", "Blonde"], ["#f3e8c8", "Platinum"], ["#a0472a", "Auburn"], ["#b8502a", "Copper"],
	["#d0702e", "Ginger"], ["#e08a4a", "Strawberry"], ["#8a3a2e", "Mahogany"], ["#6a2a2a", "Burgundy"], ["#9a9a9e", "Grey"],
	["#c8c8cc", "Silver"], ["#ece8e0", "White"], ["#5a5048", "Ash Brown"], ["#8a7a68", "Mushroom"],
	["#f4b8c8", "Pastel Pink"], ["#f0a0b8", "Rose"], ["#e0b0e8", "Lilac"], ["#b8a8e8", "Lavender"], ["#a8c8f0", "Baby Blue"],
	["#a8e0d8", "Mint"], ["#c8e8a8", "Pistachio"], ["#f8e0a0", "Butter"], ["#f8c8a0", "Peach"], ["#f0d0d0", "Rose Quartz"],
	["#c0c8e8", "Periwinkle"], ["#e8d0f0", "Orchid"],
	["#f08cb4", "Hot Pink"], ["#e04a6a", "Raspberry"], ["#d03a3a", "Cherry"], ["#f0803a", "Tangerine"], ["#f0c83a", "Sunflower"],
	["#5fb06a", "Green"], ["#2e8b8b", "Teal"], ["#3a8ad0", "Blue"], ["#5a8ee0", "Cornflower"], ["#2f4170", "Midnight"],
	["#8a5ac8", "Purple"], ["#5f3c7a", "Plum"],
]

## 8 full-face presets (cozy, every one passes the brief at default sliders). skin/eye_color are top-level appearance keys.
const PRESETS := [
	{"id": "sunny", "label": "Sunny", "skin": "#e8b994", "eye_color": "#7c6a2e",          # sun-kissed: peach wash, coral gloss, freckles
		"face": {"eye_shape": "doe", "brow": "soft_arch", "lashes": "natural", "liner": "tight", "shadow": "soft",
		"shadow_color": "#f0b080", "shadow_amt": 0.75, "blush": "sunkissed", "blush_color": "#f0a48c", "blush_amt": 0.8,
		"freckles": "cheeks", "freckle_amt": 0.8, "lip_color": "#f08070", "lip_amt": 0.75, "lip_gloss": 0.7,
		"expression": "cheerful", "face_shape": "round"}},
	{"id": "rosebud", "label": "Rosebud", "skin": "#f4d2b9", "eye_color": "#5c8ed0",       # doll: pink shimmer lids, doll lashes, pink gloss
		"face": {"eye_shape": "doe", "eye_size": 0.4, "brow": "rounded", "lashes": "doll", "liner": "classic", "shadow": "halo",
		"shadow_color": "#e8a0c0", "shadow_color2": "#f8d8e4", "shadow_amt": 0.85, "shimmer": 0.6, "blush": "apples",
		"blush_color": "#f2a0a0", "blush_amt": 0.8, "lip_color": "#e88aa0", "lip_amt": 0.85, "lip_gloss": 0.9, "pupil": 0.6,
		"face_shape": "round"}},
	{"id": "willow", "label": "Willow", "skin": "#e6d2ac", "eye_color": "#4e2e1a",         # soft glam: apricot-to-rose gradient, wing, blotted rose
		"face": {"eye_shape": "monolid", "brow": "straight", "brow_thick": 0.3, "lashes": "wispy", "liner": "soft_wing",
		"shadow": "gradient", "shadow_color": "#f0b080", "shadow_color2": "#d8707e", "shadow_amt": 0.85, "blush": "low",
		"blush_color": "#e59ab0", "blush_amt": 0.7, "lip_color": "#d8647e", "lip_amt": 0.8, "lip_style": "blotted", "lip_gloss": 0.6,
		"face_shape": "oval"}},
	{"id": "maple", "label": "Maple", "skin": "#7a4a30", "eye_color": "#4e2e1a",           # golden hour: gold halo shimmer, cat liner, berry gloss
		"face": {"eye_shape": "upturned", "brow": "natural_full", "lashes": "bold", "liner": "cat", "liner_color": "#2b1d1c",
		"shadow": "halo", "shadow_color": "#b88a6a", "shadow_color2": "#e8c070", "shadow_amt": 0.95, "shimmer": 0.8, "blush": "draped",
		"blush_color": "#b0486a", "blush_amt": 0.75, "lip_color": "#9e3f5e", "lip_amt": 0.9, "lip_gloss": 0.8, "mark": "cheek",
		"face_shape": "heart"}},
	{"id": "clover", "label": "Clover", "skin": "#f2cca8", "eye_color": "#3f8a4e",         # garden: sage lids, full freckles, nude lip
		"face": {"eye_shape": "almond", "brow": "feathered", "lashes": "wispy", "liner": "tight", "shadow": "soft",
		"shadow_color": "#7aa06a", "shadow_amt": 0.7, "blush": "apples", "blush_color": "#f0a48c", "blush_amt": 0.7,
		"freckles": "full", "freckle_amt": 0.7, "lip_color": "#c98472", "lip_amt": 0.7, "lip_gloss": 0.45,
		"expression": "gentle", "face_shape": "heart"}},
	{"id": "juniper", "label": "Juniper", "skin": "#c08b62", "eye_color": "#3a2216",       # evening: berry smoky eye, winged lashes, lined clay lip
		"face": {"eye_shape": "wide", "brow": "high_arch", "lashes": "winged", "liner": "classic", "liner_thick": 0.7,
		"liner_color": "#2b1d1c", "shadow": "smoky", "shadow_color": "#8a4a5a", "shadow_amt": 0.8, "blush": "apples",
		"blush_color": "#c9605e", "blush_amt": 0.7, "lip_color": "#a2604e", "lip_amt": 0.85, "lip_style": "lined", "lip_gloss": 0.5,
		"mark": "lip_l", "face_shape": "oval"}},
	{"id": "poppy", "label": "Poppy", "skin": "#5e3826", "eye_color": "#8c5a2e",           # bright: violet outer-V, soft wing, raspberry gloss
		"face": {"eye_shape": "doe", "eye_size": 0.3, "brow": "soft_arch", "lashes": "doll", "liner": "soft_wing",
		"liner_color": "#2b1d1c", "shadow": "outer_v", "shadow_color": "#a07ab8", "shadow_amt": 0.95, "shimmer": 0.5,
		"blush": "apples", "blush_color": "#b0486a", "blush_amt": 0.8, "lip_color": "#a84a6a", "lip_amt": 0.9, "lip_gloss": 0.9,
		"expression": "cheerful", "face_shape": "round"}},
	{"id": "dove", "label": "Dove", "skin": "#d3ae84", "eye_color": "#8a96a6",             # quiet: taupe lower smudge, no liner, bare satin lip
		"face": {"eye_shape": "downturned", "brow": "tapered", "lashes": "natural", "liner": "none", "shadow": "lower",
		"shadow_color": "#8e6a5a", "shadow_amt": 0.7, "blush": "low", "blush_color": "#d6909a", "blush_amt": 0.6,
		"lip_color": "#c98472", "lip_amt": 0.45, "lip_gloss": 0.3, "expression": "sleepy", "mark": "under_eye",
		"face_shape": "long_soft"}},
]

# ------------------------------------------------------------------ public API
static func default_face() -> Dictionary:
	return DEFAULTS.duplicate(true)

## Fills missing/invalid keys from DEFAULTS (so pre-face saves load), clamps sliders, validates colours and option ids.
## child = the look is on a child body: makeup fields fall back to CHILD_FACE unless the player chose makeup for this child.
static func sanitize(d, child := false) -> Dictionary:
	var out := default_face()
	if not (d is Dictionary):
		return _childify(out) if child else out
	for k in DEFAULTS:
		if not d.has(k): continue
		var v = d[k]
		var dv = DEFAULTS[k]
		if OPTIONS.has(k):
			if v is String and _has_option(k, v): out[k] = v
		elif dv is float or dv is int:
			if v is float or v is int:
				var r: Array = RANGES.get(k, [0.0, 1.0])
				out[k] = clampf(float(v), r[0], r[1])
		elif dv is String:
			if k.ends_with("color") or k.ends_with("color2"):
				if v is String and (v == "" and k in AUTO_COLOURS or Color.html_is_valid(v)):
					out[k] = v if v == "" else "#" + Color.html(v).to_html(false)
			elif v is String:
				out[k] = v.left(32)
		elif dv is bool:
			if v is bool: out[k] = v
	out.v = VERSION
	if child and not bool(out.child_makeup): out = _childify(out)
	return out

static func _childify(f: Dictionary) -> Dictionary:
	for k in CHILD_FACE: f[k] = CHILD_FACE[k]
	return f

static func is_child_look(appearance: Dictionary) -> bool:
	return String(appearance.get("body", "")).contains("child")

## SPEC v25 masculine body (<build>_m): bare lips are matte and close to the skin; elder_m adds soft painted age cues.
## The face{} to sanitize: a masculine body with no face data at all (villagers, pre-v25 data) gets MASC_FACE, not the feminine default.
static func face_or_default(face, body: String):
	if body.ends_with("_m") and (not (face is Dictionary) or (face as Dictionary).is_empty()): return MASC_FACE.duplicate()
	return face

static func is_masc_look(appearance: Dictionary) -> bool:
	return String(appearance.get("body", "")).ends_with("_m")

const MASC_AGE_LINES := {"elder_m": 0.55}
## A masculine look with no face{} at all (villagers, very old saves): the masculine no-makeup default instead of the feminine one.
const MASC_FACE := {"liner": "tight", "liner_thick": 0.35, "blush": "low", "blush_amt": 0.25, "brow": "straight", "brow_thick": 0.7,
	"lip_amt": 0.0, "lip_gloss": 0.15, "face_shape": "soft_square", "nose": "soft_straight", "mouth": "wide_smile"}      # Face Artist: gentle smile lines / crow's feet strength per masculine body

static func _has_option(key: String, id: String) -> bool:
	for o in OPTIONS[key]:
		if o[0] == id: return true
	return false

static func option_ids(key: String) -> Array:
	return OPTIONS.get(key, []).map(func(o): return o[0])

## A pretty random face (keeps makeup tasteful: one statement at most).
static func random_face(masc := false) -> Dictionary:
	var f := default_face()
	for k in ["eye_shape", "brow", "lashes", "blush", "expression"]:
		f[k] = option_ids(k).pick_random()
	if f.blush == "none": f.blush = "apples"
	if f.lashes == "none": f.lashes = "natural"
	f.liner = ["tight", "classic", "classic", "soft_wing", "none"].pick_random()
	f.pupil = randf_range(0.4, 0.62)
	f.eye_size = randf_range(-0.2, 0.5)
	f.blush_color = BLUSH_COLOURS.pick_random()[0] if randf() < 0.5 else ""
	f.blush_amt = randf_range(0.45, 0.8)
	f.freckles = ["none", "none", "none", "nose", "cheeks", "full", "sparse"].pick_random()
	if randf() < 0.45:
		f.shadow = ["soft", "soft", "smoky", "halo", "gradient", "cut_crease", "outer_v"].pick_random()
		f.shadow_color = SHADOW_COLOURS.pick_random()[0]
		f.shadow_color2 = SHADOW_COLOURS.pick_random()[0]
		f.shimmer = [0.0, 0.0, 0.5].pick_random()
	if randf() < 0.6:
		f.lip_color = LIP_COLOURS.slice(0, 20).pick_random()[0]
		f.lip_amt = randf_range(0.3, 0.7)
	f.lip_gloss = randf_range(0.2, 0.85)
	f.mark = "none" if randf() < 0.75 else option_ids("mark").pick_random()
	for k in SK_FAMILIES: f[k] = option_ids(k).pick_random()
	if masc:
		# masculine body (SPEC v25, Face Artist): no makeup by default, natural brows/lashes, optional stubble
		for k in ["shadow", "lip_amt", "shimmer", "mark", "paint"]: f[k] = DEFAULTS[k]
		f.lip_amt = 0.0
		f.lip_gloss = 0.15
		f.liner = ["tight", "tight", "none"].pick_random()
		f.lashes = ["natural", "natural", "none"].pick_random()
		f.brow = ["straight", "natural_full", "bushy", "angled", "soft_arch"].pick_random()
		f.brow_thick = randf_range(0.55, 0.85)
		f.eye_size = randf_range(-0.3, 0.1)
		f.blush = ["low", "none", "apples"].pick_random()
		f.blush_color = ""
		f.blush_amt = randf_range(0.15, 0.35)
		f.stubble = ["none", "none", "light", "shadow", "full"].pick_random()
		f.face_shape = ["soft_square", "long_soft", "oval", "wide_cheek", "full"].pick_random()
	return f

static func random_skin() -> String:
	return SKIN_TONES.pick_random()[0]

static func preset(id: String) -> Dictionary:
	for p in PRESETS:
		if p.id == id: return p
	return {}

## Apply a preset onto an appearance dict (face + skin + eye colour; keeps hair and clothes). Returns the new dict.
static func with_preset(appearance: Dictionary, id: String) -> Dictionary:
	var p := preset(id)
	var a := appearance.duplicate(true)
	if p.is_empty(): return a
	var f := default_face()
	for k in p.face: f[k] = p.face[k]
	# keep the player's hair two-tone choice
	var old: Dictionary = a.get("face", {})
	for k in ["hair_pattern", "hair_color2", "hair_blend"]:
		if old.has(k): f[k] = old[k]
	f.preset = id
	f.child_makeup = false                      # a preset on a child body is applied without makeup
	a.face = sanitize(f, is_child_look(a))
	a.skin = p.skin
	a.eye_color = p.eye_color
	return a

## True if any mesh under root has a blend shape starting with prefix (e.g. "fs_") — for the creator to show kit-only rows.
static func has_shape_family(root: Node, prefix: String) -> bool:
	if root == null: return false
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (m as MeshInstance3D).mesh
		if mesh is ArrayMesh:
			for i in (mesh as ArrayMesh).get_blend_shape_count():
				if String((mesh as ArrayMesh).get_blend_shape_name(i)).begins_with(prefix): return true
	return false

# ------------------------------------------------------------------ derived colours
static func _luma(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114

static func _deep(skin: Color) -> float:
	return 1.0 - clampf((_luma(skin) - 0.25) / 0.5, 0.0, 1.0)

static func natural_lip(skin: Color) -> Color:
	var c := Color(skin.r * 0.93, skin.g * 0.64, skin.b * 0.64)
	c.s = minf(c.s * 1.15, 1.0)
	return c.lerp(Color("8f3f52"), 0.40 * _deep(skin))      # deeper rose / berry on deep tones, never coral or grey

## Blush hue per skin tone: rose on light, warm rose on medium, berry-plum on deep.
static func default_blush(skin: Color) -> Color:
	var l := _luma(skin)
	if l > 0.68: return Color("ee8f98")
	if l > 0.45: return Color("d86a72").lerp(Color("ee8f98"), (l - 0.45) / 0.23)
	return Color("b0486a").lerp(Color("d86a72"), clampf((l - 0.25) / 0.2, 0.0, 1.0))

static func default_freckle(skin: Color) -> Color:
	return Color(skin.r * 0.74, skin.g * 0.58, skin.b * 0.50)

## Albedo actually used for a skin tone: the lightest tones keep some headroom so a bright warm key never flattens them to white.
static func _skin_albedo(skin: Color) -> Color:
	var mx := maxf(skin.r, maxf(skin.g, skin.b))
	var k := lerpf(1.0, minf(1.0, 0.86 / maxf(mx, 0.01)), 0.85)
	return Color(skin.r * k, skin.g * k, skin.b * k)

static func _hex(s, fallback: Color) -> Color:
	return Color.html(s) if s is String and s != "" and Color.html_is_valid(s) else fallback

# ------------------------------------------------------------------ apply
static var _prep_cache: Dictionary = {}      # "<mesh id>|<frame>" -> ArrayMesh
static var _aabb_cache: Dictionary = {}      # "<mesh id>|<surface>" -> AABB
static var _invisible_mat: ShaderMaterial
static var _sclera_mat: StandardMaterial3D

## Meshes that make up the face region. "Head" also matches the kit's "HeadKit"; Teeth are left to their imported materials.
const HEAD_PREFIXES := ["Body_Head", "Head", "Lid", "Liner", "Lash", "Brow", "Lips", "FacePaint", "Eye", "Cornea", "Catchlight"]

static func apply(root: Node, appearance: Dictionary) -> void:
	if root == null: return
	var child := is_child_look(appearance)
	var f := sanitize(face_or_default(appearance.get("face", {}), String(appearance.get("body", ""))), child)
	var skin := _hex(appearance.get("skin", ""), Color("efbb92"))
	var hair := _hex(appearance.get("hair_color", ""), Color("7a4a2c"))
	var eye := _hex(appearance.get("eye_color", ""), Color("2e8049"))
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	var fr := _frame(meshes)
	var u := _face_uniforms(f, skin, fr, hair)
	var masc := is_masc_look(appearance)
	u.age_lines = float(MASC_AGE_LINES.get(String(appearance.get("body", "")), 0.0))
	var deep := 1.0 - clampf((_luma(skin) - 0.25) / 0.5, 0.0, 1.0)
	# Eye/face kit head: at DEFAULT options the kit's own approved art is shown untouched (brow strips, liner, lash cards, lips,
	# iris + catch-light decals, FacePaint blush), so the in-engine face matches the approved bust. An option that differs from
	# its default swaps only that one part to the facestyle shader. Makeup adds on top; it never replaces the base look.
	var kit: bool = fr.get("kit", false)
	var nat := {
		"brow": kit and f.brow == DEFAULTS.brow,
		"liner": kit and f.liner == DEFAULTS.liner and String(f.liner_color) == String(DEFAULTS.liner_color),
		"lash": kit and f.lashes == DEFAULTS.lashes and String(f.lash_color) == "",
		"lips": kit and float(f.lip_amt) <= 0.001,
		"iris": kit and f.pupil_style == "round" and absf(float(f.pupil) - float(DEFAULTS.pupil)) < 0.06,
		"paint": kit and f.blush == DEFAULTS.blush and String(f.blush_color) == "",
	}
	if nat.paint:      # the kit FacePaint carries blush, nose tip and lid tint: do not draw them twice
		u.blush_amt = 0.0
		u.lid_tint_amt = 0.0
		u.nose_rosy = 0.0
	if kit:            # kit liner strip / lash cards do the line; the skin only paints the wing for wing styles
		u.lash_on = 0.0
		u.brow_on = 0.0
		u.liner_line = 0.0
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var nm := String(mi.name)
		var head := _is_head_mesh(nm)
		if head and not fr.is_empty(): _prepare(mi, fr)
		for si in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(si)
			var role := src.resource_name.to_lower().get_slice(".", 0) if src else ""
			match role:
				"skin":
					var two_sided: bool = src is BaseMaterial3D and (src as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
					var sm := _mat(mi, si, SKIN_DS_SHADER if two_sided else SKIN_SHADER)
					var vcol := true
					if src is BaseMaterial3D: vcol = (src as BaseMaterial3D).vertex_color_use_as_albedo
					sm.set_shader_parameter("albedo", _skin_albedo(skin))
					sm.set_shader_parameter("use_vertex_color", vcol)
					sm.set_shader_parameter("roughness", 0.56 + 0.10 * deep)
					sm.set_shader_parameter("specular", 0.35 - 0.08 * deep)
					sm.set_shader_parameter("sheen_tint", minf(0.6 + 0.5 * deep, 1.0))
					sm.set_shader_parameter("shadow_tint", Color(0.78, 0.70, 0.86).lerp(Color(1.0, 0.66, 0.66), deep))   # lavender -> warm plum-brown
					sm.set_shader_parameter("shadow_lift", 0.08 + 0.30 * deep)
					sm.set_shader_parameter("lit_floor", 0.26 * smoothstep(0.35, 1.0, deep))
					sm.set_shader_parameter("rim_amount", 0.15 * (1.0 - 0.7 * deep))
					sm.set_shader_parameter("vc_amount", 0.45 * (1.0 - deep))
					sm.set_shader_parameter("sss_color", Color("e06a4e").lerp(Color("b8452e"), deep))
					sm.set_shader_parameter("spec_soft", 0.07 - 0.05 * deep)   # deeper tones: a touch more sheen, never ashy
					var face_on := head and not fr.is_empty() and not nm.begins_with("Eye")
					sm.set_shader_parameter("use_face", face_on)
					sm.set_shader_parameter("vc_value_only", 1.0 if face_on and not kit else 0.0)   # kit lids/head carry painted tints in vertex colour
					sm.set_shader_parameter("lip_mode", false)
					if face_on: _set_all(sm, u)
				"lips":
					var sm := _mat(mi, si, SKIN_SHADER)
					sm.set_shader_parameter("albedo", _skin_albedo(skin))
					sm.set_shader_parameter("use_face", false)
					sm.set_shader_parameter("lip_mode", not fr.is_empty())
					sm.set_shader_parameter("use_vertex_color", false)
					_set_all(sm, u)
				"kit_lips":
					# always the soft facestyle lip shader on the kit lips (kit shape + kit colour as the bare lip): the imported
					# StandardMaterial showed a gloss streak and its roughness map as a lace pattern under hard light (AD round 60)
					var sm := _mat(mi, si, LIPS_SHADER)
					var tex: Texture2D = (src as BaseMaterial3D).albedo_texture if src is BaseMaterial3D else null
					if tex == null and ResourceLoader.exists(KIT_LIPS_TEX): tex = load(KIT_LIPS_TEX)
					sm.set_shader_parameter("lips_tex", tex)
					if fr.has("mouth_w"): sm.set_shader_parameter("kit_half_w", float(fr.mouth_w) / float(fr.k))
					sm.render_priority = 1
					_set_all(sm, u)
					sm.set_shader_parameter("child_soft", 1.0 if child and float(f.lip_amt) <= 0.001 else 0.0)   # small, soft, no adult shaping
					sm.set_shader_parameter("skin_tone", _skin_albedo(skin))
					sm.set_shader_parameter("masc_bare", 1.0 if masc and not child and float(f.lip_amt) <= 0.001 else 0.0)
				"eye", "kit_iris":
					var c := eye
					if nm.contains("Right") and String(f.eye_color2) != "": c = _hex(f.eye_color2, eye)
					if role == "kit_iris" and nat.iris:
						# the kit's own iris look (painted mask as authored); my shader in "plain" mode because the kit disc is
						# concave / double-sided and kit_iris.gdshader culls back faces (iris vanished in Forward+)
						var km := _mat(mi, si, IRIS_SHADER)
						if ResourceLoader.exists(IRIS_MASK): km.set_shader_parameter("iris_mask", load(IRIS_MASK))
						var ko := c.darkened(0.62)
						ko.s = minf(ko.s * 1.2, 1.0)
						km.set_shader_parameter("iris_outer", ko)
						km.set_shader_parameter("iris_mid", c)
						km.set_shader_parameter("iris_inner", c.lightened(0.45).lerp(Color("d8e08a"), 0.2))
						km.set_shader_parameter("plain", true)
						continue
					var sm := _mat(mi, si, IRIS_SHADER)
					sm.set_shader_parameter("plain", false)
					_set_iris(sm, c, f)
					sm.set_shader_parameter("lid_shade", 0.0 if fr.get("kit", false) else 0.8)
					if role == "kit_iris":
						sm.set_shader_parameter("uv_c", Vector2(0.5, 0.5))
						sm.set_shader_parameter("uv_r", Vector2(0.463, 0.463))
					else:
						var ub := _uv_bounds(mi.mesh, si)
						sm.set_shader_parameter("uv_c", ub.get_center())
						sm.set_shader_parameter("uv_r", ub.size * 0.5)
				"fixed_white":
					var scm := _mat(mi, si, SCLERA_SHADER)
					if fr.has("lid_y"): scm.set_shader_parameter("lid_y", fr.lid_y)
				"fixed_shine":
					mi.set_surface_override_material(si, _invisible())
				"kit_catchlight", "kit_catchlight_small":
					mi.set_surface_override_material(si, null if nat.iris else _invisible())
				"kit_facepaint":
					if nat.paint: _native_tint(mi, si, src, Color(1, 1, 1, clampf(float(f.blush_amt) / float(DEFAULTS.blush_amt), 0.0, 1.5)))
					else: mi.set_surface_override_material(si, _invisible())
				"kit_brow":
					if nat.brow:
						var bc := _hex(f.brow_color, hair.darkened(0.3))      # hair x 0.7, same as the plain kit loader (AD)
						bc.a = float(f.brow_opacity) / float(DEFAULTS.brow_opacity)
						_native_tint(mi, si, src, bc)
					else: _brow(mi, si, f, hair, false)
				"hair":
					if nm.begins_with("Brow"):
						if fr.has("brow_c"): mi.set_surface_override_material(si, _invisible())   # brows are painted on the skin
						else: _brow(mi, si, f, hair, true)
				"fixed_lash", "kit_liner", "kit_lash", "kit_lash_lower":
					if role != "fixed_lash":
						# Eye/face kit: the liner strip and lash cards always keep the kit's approved art (a restyle of them read as a
						# black bar over the eye in the creator). Options: "none" hides them, colour tints them; wings are painted on the skin.
						if (role == "kit_liner" and f.liner == "none") or (role != "kit_liner" and f.lashes == "none"):
							mi.set_surface_override_material(si, _invisible())
						elif role == "kit_liner" and not nat.liner and String(f.liner_color) != String(DEFAULTS.liner_color):
							_native_tint(mi, si, src, _hex(f.liner_color, Color("2b1d1c")))
						elif role != "kit_liner" and String(f.lash_color) != "":
							_native_tint(mi, si, src, _hex(f.lash_color, Color("2b1d1c")))
						else:
							mi.set_surface_override_material(si, null)
						continue
					var sm := _mat(mi, si, LASH_SHADER)
					var mode := 1 if role == "fixed_lash" else (2 if role == "kit_liner" else 0)
					_set_lash(sm, f, mode, role == "kit_lash_lower")
					if mode == 0 and src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture != null:   # kit cards: keep the kit's painted clumps
						sm.set_shader_parameter("lash_tex", (src as BaseMaterial3D).albedo_texture)
						sm.set_shader_parameter("use_tex", true)
						for k2 in ["eye_r", "open_w"]:
							if fr.has(k2): sm.set_shader_parameter(k2, fr[k2])
					if mode == 1 and fr.get("paint_lash", false): sm.set_shader_parameter("amount", 0.0)   # lashes painted on the skin
		# eye shape / size / expression / kit shape-key families
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0:
			_set_keys(mi, f, child)
	_hair_two_tone(meshes, f, hair)
	_clamp_lids(root, meshes, child)

# ------------------------------------------------------------------ eyelid cover (AD round 65: 25-33 % of the iris)
## Vertex positions of one surface with the instance's current blend weights (overrides: {key: weight}). Bind space.
static func _posed(mi: MeshInstance3D, surface: int, overrides := {}) -> PackedVector3Array:
	var mesh := mi.mesh as ArrayMesh
	var arr := mesh.surface_get_arrays(surface)
	if arr.size() != Mesh.ARRAY_MAX or arr[Mesh.ARRAY_VERTEX] == null: return PackedVector3Array()
	var base: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var out := base.duplicate()
	if mesh.get_blend_shape_count() == 0: return out
	var bsa: Array = mesh.surface_get_blend_shape_arrays(surface)
	if bsa.size() != mesh.get_blend_shape_count(): return out
	var rel := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	for k in mesh.get_blend_shape_count():
		var key := String(mesh.get_blend_shape_name(k))
		var w: float = float(overrides[key]) if overrides.has(key) else mi.get_blend_shape_value(k)
		if absf(w) < 1e-4: continue
		var sv: PackedVector3Array = bsa[k][Mesh.ARRAY_VERTEX]
		if sv.size() != base.size(): continue
		for i in out.size():
			out[i] += (sv[i] if rel else sv[i] - base[i]) * w
	return out

## Cached raw geometry per mesh surface: bind positions, indices, blend arrays (shared by every character using that mesh).
static var _geo_cache := {}

static func _geo(mesh: ArrayMesh, s: int) -> Dictionary:
	var key := "%d|%d" % [mesh.get_instance_id(), s]
	if _geo_cache.has(key): return _geo_cache[key]
	var g := {}
	var arr := mesh.surface_get_arrays(s)
	if arr.size() == Mesh.ARRAY_MAX and arr[Mesh.ARRAY_VERTEX] != null:
		g.base = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx == null:
			idx = PackedInt32Array()
			for v in (g.base as PackedVector3Array).size(): idx.append(v)
		g.idx = idx
		g.bs = mesh.surface_get_blend_shape_arrays(s) if mesh.get_blend_shape_count() > 0 else []
		g.cols = {}
	_geo_cache[key] = g
	return g

## Triangles (posed with the instance's blend weights + overrides) of one surface whose bind x-range touches [x0, x1].
static func _column_tris(mi: MeshInstance3D, s: int, x0: float, x1: float, overrides: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	var mesh := mi.mesh as ArrayMesh
	if mesh == null: return out
	var g := _geo(mesh, s)
	if g.is_empty(): return out
	var base: PackedVector3Array = g.base
	var idx: PackedInt32Array = g.idx
	var ck := "%.4f|%.4f" % [x0, x1]
	if not (g.cols as Dictionary).has(ck):
		var tl := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			var a := base[idx[t]].x; var b := base[idx[t + 1]].x; var c := base[idx[t + 2]].x
			if maxf(a, maxf(b, c)) >= x0 and minf(a, minf(b, c)) <= x1:
				tl.append(idx[t]); tl.append(idx[t + 1]); tl.append(idx[t + 2])
		g.cols[ck] = tl
	var tl2: PackedInt32Array = g.cols[ck]
	if tl2.is_empty(): return out
	var bs: Array = g.bs
	var ws := []
	for k in bs.size():
		var key := String(mesh.get_blend_shape_name(k))
		var w: float = float(overrides[key]) if overrides.has(key) else mi.get_blend_shape_value(k)
		if absf(w) > 1e-4: ws.append([k, w])
	var rel := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	out.resize(tl2.size())
	for n in tl2.size():
		var v := tl2[n]
		var p := base[v]
		for kw in ws:
			var sv: PackedVector3Array = bs[kw[0]][Mesh.ARRAY_VERTEX]
			if v < sv.size(): p += (sv[v] if rel else sv[v] - base[v]) * float(kw[1])
		out[n] = p
	return out

## Nearest hit distance of a ray on a flat triangle list (INF if none). Own Moller-Trumbore with a scale-free tolerance:
## Geometry3D.ray_intersects_triangle treats determinants below 1e-5 as parallel, which rejects every millimetre-sized eye triangle.
static func _ray_hit(tris: PackedVector3Array, from: Vector3, dir: Vector3) -> float:
	var best := INF
	for t in range(0, tris.size() - 2, 3):
		var v0 := tris[t]
		var e1 := tris[t + 1] - v0
		var e2 := tris[t + 2] - v0
		var h := dir.cross(e2)
		var a := e1.dot(h)
		if absf(a) < 1e-14: continue
		var f := 1.0 / a
		var sv := from - v0
		var u := f * sv.dot(h)
		if u < 0.0 or u > 1.0: continue
		var q := sv.cross(e1)
		var v := f * dir.dot(q)
		if v < 0.0 or u + v > 1.0: continue
		var dist := f * e2.dot(q)
		if dist > 0.0: best = minf(best, dist)
	return best

## Fraction of the iris height hidden by the upper lid, as seen straight on (left eye): straight-on rays down the iris centre
## line; the visible top is the highest point where a ray reaches the iris before any lid shell, liner strip or head skin.
## -1 if the head has no kit lids / eye. overrides: blend weights to use instead of the current ones (e.g. {"blink": 0.3}).
static func lid_cover(root: Node, overrides := {}) -> float:
	var eye: MeshInstance3D = null
	var occ := []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		if nm == "EyeLeft": eye = n
		elif nm in ["LidUpperLeft", "LinerLeft", "HeadKit"] and (n as MeshInstance3D).is_visible_in_tree(): occ.append(n)
	if eye == null or eye.mesh == null or occ.is_empty(): return -1.0
	var iris_s := -1
	for s in eye.mesh.get_surface_count():
		var m := eye.mesh.surface_get_material(s)
		if m and m.resource_name.to_lower().begins_with("kit_iris"): iris_s = s
	if iris_s < 0: return -1.0
	var all_iris := _column_tris(eye, iris_s, -INF, INF, overrides)
	if all_iris.is_empty(): return -1.0
	var lo := INF; var hi := -INF; var xl := INF; var xr := -INF; var zf := -INF
	for p in all_iris:
		lo = minf(lo, p.y); hi = maxf(hi, p.y); xl = minf(xl, p.x); xr = maxf(xr, p.x); zf = maxf(zf, p.z)
	var cx := (xl + xr) * 0.5
	var r := (hi - lo) * 0.5
	if r <= 0.0: return -1.0
	var hw := r * 0.12
	var iris := PackedVector3Array()
	for t in range(0, all_iris.size() - 2, 3):
		var a := all_iris[t].x; var b := all_iris[t + 1].x; var c := all_iris[t + 2].x
		if maxf(a, maxf(b, c)) >= cx - hw and minf(a, minf(b, c)) <= cx + hw:
			iris.append(all_iris[t]); iris.append(all_iris[t + 1]); iris.append(all_iris[t + 2])
	var blockers := PackedVector3Array()
	for e in occ:
		var em := e as MeshInstance3D
		for s in em.mesh.get_surface_count():
			var sm := em.get_surface_override_material(s)
			if sm != null and sm == _invisible_mat: continue             # liner "none": hidden, does not cover
			var src := em.mesh.surface_get_material(s)
			if src and not (src.resource_name.to_lower().begins_with("skin") or src.resource_name.to_lower().begins_with("kit_liner")): continue
			blockers.append_array(_column_tris(em, s, cx - hw - 0.006, cx + hw + 0.006, overrides))
	var dir := Vector3(0, 0, -1)
	var steps := 80
	var vis_top := -INF
	for k in steps + 1:
		var y := hi - (2.0 * r) * float(k) / float(steps)
		var from := Vector3(cx, y, zf + 0.08)
		var ti := _ray_hit(iris, from, dir)
		if ti == INF: continue
		if _ray_hit(blockers, from, dir) < ti - 1e-5: continue
		vis_top = y
		break
	if vis_top == -INF: return 1.0
	return clampf((hi - vis_top) / (2.0 * r), 0.0, 1.0)

## Holds the upper-lid cover inside LID_COVER with a resting blink offset (stored on the root as meta "fc_blink_rest", which
## CharacterModel's blink timer adds its blinks on top of). Negative = lid lifted a little, positive = lowered.
static func _clamp_lids(root: Node, meshes: Array, child: bool) -> void:
	root.set_meta("fc_blink_rest", 0.0)
	if _no_rebuild(): return
	var c0 := lid_cover(root, {"blink": 0.0})
	if c0 < 0.0: return
	var lo: float = LID_COVER.child_lo if child else LID_COVER.lo
	var hi: float = LID_COVER.child_hi if child else LID_COVER.hi
	var target := clampf(c0, lo + 0.02, hi - 0.02)          # inside the range: keep the look's own lid; outside: just inside
	var rest := 0.0
	if absf(target - c0) > 0.005:
		# secant on the blink weight (blink closes the upper lid; a small negative weight lifts it)
		var b0 := 0.0; var f0 := c0 - target
		var b1 := 0.3 if target > c0 else -0.2
		var f1 := lid_cover(root, {"blink": b1}) - target
		for it in 4:
			if absf(f1 - f0) < 1e-4: break
			var b2 := clampf(b1 - f1 * (b1 - b0) / (f1 - f0), -0.35, 0.8)
			b0 = b1; f0 = f1; b1 = b2
			f1 = lid_cover(root, {"blink": b1}) - target
			if absf(f1) < 0.006: break
		rest = b1
	root.set_meta("fc_blink_rest", rest)
	root.set_meta("fc_lid_cover", lid_cover(root, {"blink": rest}))
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var bi := mi.find_blend_shape_by_name("blink")
		if bi >= 0: mi.set_blend_shape_value(bi, rest)

## Kit part shown with its own imported material, only tinted (brows = hair colour, FacePaint = blush amount). Copy kept per surface.
static func _native_tint(mi: MeshInstance3D, si: int, src: Material, col: Color) -> void:
	if not (src is BaseMaterial3D):
		mi.set_surface_override_material(si, null)
		return
	var cur := mi.get_surface_override_material(si)
	if not (cur is BaseMaterial3D and cur.has_meta("fc_native")):
		cur = (src as BaseMaterial3D).duplicate()
		cur.set_meta("fc_native", true)
		mi.set_surface_override_material(si, cur)
	col.a = clampf(col.a, 0.0, 1.0) if (src as BaseMaterial3D).albedo_color.a >= 1.0 else clampf(col.a * (src as BaseMaterial3D).albedo_color.a, 0.0, 1.0)
	(cur as BaseMaterial3D).albedo_color = col

static func _is_head_mesh(nm: String) -> bool:
	for p in HEAD_PREFIXES:
		if nm.begins_with(p): return true
	return false

static func _mat(mi: MeshInstance3D, si: int, shader: Shader) -> ShaderMaterial:
	var cur := mi.get_surface_override_material(si)
	if cur is ShaderMaterial and (cur as ShaderMaterial).shader == shader: return cur
	var sm := ShaderMaterial.new()
	sm.shader = shader
	mi.set_surface_override_material(si, sm)
	return sm

static func _set_all(sm: ShaderMaterial, u: Dictionary) -> void:
	for k in u: sm.set_shader_parameter(k, u[k])

static func _invisible() -> ShaderMaterial:
	if _invisible_mat == null:
		_invisible_mat = ShaderMaterial.new()
		_invisible_mat.shader = HIDDEN_SHADER
	return _invisible_mat

static func _sclera() -> StandardMaterial3D:
	if _sclera_mat == null:
		_sclera_mat = StandardMaterial3D.new()
		_sclera_mat.albedo_color = Color("f1e8df")
		_sclera_mat.roughness = 0.15
	return _sclera_mat

static func _idx(key: String, id: String) -> int:
	var ids := option_ids(key)
	return maxi(ids.find(id), 0)

## Uniforms shared by every face-skin / lip material.
static func _face_uniforms(f: Dictionary, skin: Color, fr: Dictionary, hair := Color("7a4a2c")) -> Dictionary:
	var u := {}
	if not fr.is_empty():
		for k in ["eye_r", "lid_y", "low_y", "open_w", "open_dx", "lid_tilt", "mouth_c", "mouth_w", "nose_tip"]:
			if fr.has(k): u[k] = fr[k]
	u.eye_x = EYE_X
	var blush := _hex(f.blush_color, default_blush(skin))
	u.blush_col = blush
	u.blush_style = _idx("blush", f.blush)
	var deep := 1.0 - clampf((_luma(skin) - 0.25) / 0.5, 0.0, 1.0)
	u.blush_amt = float(f.blush_amt) * 0.50
	u.blush_glow = smoothstep(0.45, 0.9, deep)
	u.blush_mult = 0.10 + 0.40 * (1.0 - deep)
	u.lid_tint_amt = 0.07 * (1.0 - deep)
	u.nose_rosy = 0.12 * (1.0 - 0.6 * deep)
	u.lip_paint = 0.0 if fr.get("kit", false) else 1.0
	u.blush_drop = Vector2(0.0, 0.0) if fr.get("kit", false) else Vector2(0.004, -0.014)   # body head: big eyes, keep blush off the lower lid
	u.lid_tint_col = Color("c98a8e").lerp(Color("8a4a5a"), deep)
	u.shadow_col = _hex(f.shadow_color, Color("c98a8e"))
	u.shadow_col2 = _hex(f.shadow_color2, Color("f0cca8"))
	u.shadow_amt = minf(float(f.shadow_amt) * 1.3, 1.0)
	u.shadow_style = _idx("shadow", f.shadow)
	u.shimmer = float(f.shimmer)
	u.liner_col = _hex(f.liner_color, Color("2b1d1c"))
	u.liner_style = _idx("liner", f.liner)
	u.liner_thick = float(f.liner_thick)
	u.freck_col = _hex(f.freckle_color, default_freckle(skin))
	u.freck_amt = float(f.freckle_amt)
	u.freck_style = _idx("freckles", f.freckles)
	u.mark_on = 0.0 if f.mark == "none" else 1.0
	u.mark_pos = MARKS.get(f.mark, Vector2.ZERO)
	u.paint_style = _idx("paint", f.paint)
	u.paint_col = _hex(f.paint_color, Color("f2a6c0"))
	u.lip_natural = skin.lerp(natural_lip(skin), 0.72)      # bare lips: a soft tint of the skin, not lipstick
	u.lip_col = _hex(f.lip_color, Color("d8647e"))
	u.lip_amt = float(f.lip_amt)
	u.lip_gloss = float(f.lip_gloss)
	u.lip_style = _idx("lip_style", f.lip_style)
	u.stubble_style = _idx("stubble", f.stubble)
	u.stubble_amt = float(f.stubble_amt)
	u.stubble_col = _hex(f.stubble_color, hair.darkened(0.35))
	# brows / lashes painted in face space (heads without the eye/face kit's brow strips / lash cards)
	u.brow_on = 1.0 if fr.has("brow_c") else 0.0
	if fr.has("brow_c"):
		u.brow_c = fr.brow_c
		u.brow_size = fr.brow_size
		u.brow_tilt = fr.brow_tilt
		u.brow_shape_i = _idx("brow", f.brow)
		u.brow_thick = float(f.brow_thick) * 0.5 - 0.68   # strip is tall (room for the arch), so the stroke is a thin share of it
		u.brow_opacity = float(f.brow_opacity)
		u.brow_col = _hex(f.brow_color, hair.darkened(0.4))
	u.lash_on = 1.0 if fr.get("paint_lash", false) else 0.0
	if fr.get("paint_lash", false):
		var st: Dictionary = LASHES.get(f.lashes, LASHES.natural)
		var liner := _hex(f.liner_color, Color("2b1d1c"))
		u.lash_col = _hex(f.lash_color, liner.darkened(0.15))
		u.lash_a = Vector4(clampf(st.density * 0.25, 5.0, 7.0), st.len_in, st.len_mid, st.len_out) * (1.0 if st.amount > 0.0 else 0.0)
		u.lash_b = Vector4(st.tilt, st.curl, st.strand_w, st.jitter)
		u.lash_lower = float(st.lower) * float(st.amount)
		u.lash_len = 0.32
	return u

static func _set_iris(sm: ShaderMaterial, c: Color, f: Dictionary) -> void:
	if ResourceLoader.exists(IRIS_MASK): sm.set_shader_parameter("iris_mask", load(IRIS_MASK))
	var outer := c.darkened(0.55)
	outer.s = minf(outer.s * 1.15, 1.0)
	var inner := c.lightened(0.38).lerp(Color("f2d27a"), 0.12)
	sm.set_shader_parameter("iris_outer", outer)
	sm.set_shader_parameter("iris_mid", c)
	sm.set_shader_parameter("iris_inner", inner)
	sm.set_shader_parameter("pupil", float(f.pupil))
	sm.set_shader_parameter("pupil_style", _idx("pupil_style", f.pupil_style))
	sm.set_shader_parameter("sparkle", float(f.sparkle))

static func _brow(mi: MeshInstance3D, si: int, f: Dictionary, hair: Color, uv2: bool) -> void:
	var sm := _mat(mi, si, BROW_SHADER)
	sm.set_shader_parameter("brow_col", _hex(f.brow_color, hair.darkened(0.4)))
	sm.set_shader_parameter("opacity", float(f.brow_opacity))
	sm.set_shader_parameter("thick", float(f.brow_thick))
	sm.set_shader_parameter("shape", _idx("brow", f.brow))
	sm.set_shader_parameter("use_uv2", uv2)
	sm.set_shader_parameter("strip_arched", 0.0 if uv2 else 1.0)   # kit strips carry the arch in the mesh
	sm.render_priority = 1

static func _set_lash(sm: ShaderMaterial, f: Dictionary, mode: int, lower: bool) -> void:
	var st: Dictionary = LASHES.get(f.lashes, LASHES.natural)
	for k in st:
		if k != "lower": sm.set_shader_parameter(k, st[k])
	var liner := _hex(f.liner_color, Color("2b1d1c"))
	sm.set_shader_parameter("mode", mode)
	sm.set_shader_parameter("liner_col", liner)
	sm.set_shader_parameter("lash_col", _hex(f.lash_color, liner.darkened(0.15)))
	var lw: Array = LINER_W.get(f.liner, LINER_W.classic)
	var th := lerpf(0.75, 1.3, float(f.liner_thick))
	sm.set_shader_parameter("liner_w", minf((lw[0] if mode == 1 else lw[1]) * th, 1.0))
	sm.set_shader_parameter("liner_flare", lw[2])
	sm.set_shader_parameter("is_lower", 1.0 if lower else 0.0)
	sm.set_shader_parameter("lower", st.lower)
	sm.render_priority = 2

static func _set_keys(mi: MeshInstance3D, f: Dictionary, child := false) -> void:
	var w := {}
	for k in EYE_KEYS: w[k] = 0.0
	for k in EYE_SHAPES.get(f.eye_shape, {}): w[k] = EYE_SHAPES[f.eye_shape][k]
	w.eye_size = float(f.eye_size)
	if child:
		w.eye_size = clampf(w.eye_size + float(CHILD_EYE.eye_size), -1.0, 1.0)
		w.fc_low_lid = float(CHILD_EYE.fc_low_lid)
	w.soft_smile = 0.0
	w.smile = 0.0
	for k in EXPRESSIONS.get(f.expression, {}): w[k] = float(w.get(k, 0.0)) + EXPRESSIONS[f.expression][k]
	var mesh := mi.mesh as ArrayMesh
	for i in mesh.get_blend_shape_count():
		var n := String(mesh.get_blend_shape_name(i))
		if w.has(n):
			mi.set_blend_shape_value(i, w[n])
			continue
		for fam in SK_FAMILIES:
			var pre: String = SK_FAMILIES[fam]
			if n.begins_with(pre): mi.set_blend_shape_value(i, 1.0 if n == pre + String(f[fam]) else 0.0)

static func _hair_two_tone(meshes: Array, f: Dictionary, hair: Color) -> void:
	var c2 := _hex(f.hair_color2, Color("e8c473"))
	var blend := float(f.hair_blend)
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null or String(mi.name).begins_with("Brow"): continue
		for si in mi.get_surface_override_material_count():
			var sm = mi.get_surface_override_material(si)
			# hair WITHOUT the hair kit shader (old v2/hair GLBs): vertical-gradient fallback, baked into UV2 once per mesh
			var src0 := _src_mesh(mi).surface_get_material(si) if si < _src_mesh(mi).get_surface_count() else null
			var is_hair := src0 != null and src0.resource_name.to_lower().get_slice(".", 0) == "hair"
			if is_hair and (sm == null or sm is BaseMaterial3D) and f.hair_pattern != "none":
				_prepare_hair(mi)
				var hm := ShaderMaterial.new()
				hm.shader = HAIR2_SHADER
				if sm is BaseMaterial3D:
					hm.set_shader_parameter("use_vertex_color", (sm as BaseMaterial3D).vertex_color_use_as_albedo)
					hm.set_shader_parameter("roughness", (sm as BaseMaterial3D).roughness)
				mi.set_surface_override_material(si, hm)
				sm = hm
			if sm is ShaderMaterial and (sm as ShaderMaterial).shader == HAIR2_SHADER:
				match f.hair_pattern:
					"ombre":
						sm.set_shader_parameter("albedo", hair); sm.set_shader_parameter("tip_tint", c2)
						sm.set_shader_parameter("tip_start", lerpf(0.66, 0.46, blend)); sm.set_shader_parameter("tip_soft", lerpf(0.10, 0.34, blend))
						sm.set_shader_parameter("amount", 1.0)
					"roots":
						sm.set_shader_parameter("albedo", c2); sm.set_shader_parameter("tip_tint", hair)
						sm.set_shader_parameter("tip_start", lerpf(0.12, 0.24, blend)); sm.set_shader_parameter("tip_soft", lerpf(0.06, 0.24, blend))
						sm.set_shader_parameter("amount", 1.0)
					_:
						sm.set_shader_parameter("albedo", hair); sm.set_shader_parameter("amount", 0.0)
				continue
			if not (sm is ShaderMaterial) or (sm as ShaderMaterial).shader == null: continue
			if not (sm as ShaderMaterial).shader.resource_path.ends_with("hair_kit.gdshader"): continue
			match f.hair_pattern:
				"ombre":
					sm.set_shader_parameter("albedo", hair)
					sm.set_shader_parameter("tip_tint", _tint_ratio(hair, c2))
					sm.set_shader_parameter("tip_tint_amount", lerpf(0.6, 1.0, float(f.hair_blend)))
				"roots":
					sm.set_shader_parameter("albedo", c2)
					sm.set_shader_parameter("tip_tint", _tint_ratio(c2, hair))
					sm.set_shader_parameter("tip_tint_amount", 1.0)
				_:
					sm.set_shader_parameter("albedo", hair)
					sm.set_shader_parameter("tip_tint_amount", 0.0)

## hair_kit.gdshader multiplies the hair colour by its tip tint (in linear light). Returns the tint that turns `from` into `to`.
static func _tint_ratio(from: Color, to: Color) -> Color:
	var a := from.srgb_to_linear()
	var b := to.srgb_to_linear()
	var r := Color(minf(b.r / maxf(a.r, 0.004), 40.0), minf(b.g / maxf(a.g, 0.004), 40.0), minf(b.b / maxf(a.b, 0.004), 40.0))
	return r.linear_to_srgb()

# ------------------------------------------------------------------ face frame + mesh preparation
static func _aabb(mesh: Mesh, surface := -1) -> AABB:
	var key := "%d|%d" % [mesh.get_instance_id(), surface]
	if _aabb_cache.has(key): return _aabb_cache[key]
	var box := AABB()
	var first := true
	for s in mesh.get_surface_count():
		if surface >= 0 and s != surface: continue
		var v: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for p in v:
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	_aabb_cache[key] = box
	return box

static func _uv_bounds(mesh: Mesh, surface: int) -> Rect2:
	var uv: PackedVector2Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]
	if uv.is_empty(): return Rect2(0, 0, 1, 1)
	var r := Rect2(uv[0], Vector2.ZERO)
	for p in uv: r = r.expand(p)
	return r

static func _src_mesh(mi: MeshInstance3D) -> Mesh:
	return mi.get_meta("fc_src") if mi.has_meta("fc_src") else mi.mesh

## Eye centres, scale and landmarks of this character's head, in bind pose (skeleton space). {} = no eyes found.
static func _frame(meshes: Array) -> Dictionary:
	var eyes := {}
	var lips := AABB()
	var has_lips := false
	var kit := false
	var brow_mesh: Mesh = null
	var lash_cards := false
	for m in meshes:
		var mi := m as MeshInstance3D
		var nm := String(mi.name)
		var mesh := _src_mesh(mi)
		if mesh == null: continue
		if nm.begins_with("EyeLeft") or nm.begins_with("EyeRight"):
			eyes["L" if nm.begins_with("EyeLeft") else "R"] = _aabb(mesh)
		elif nm.begins_with("LidUpper"):
			kit = true
		elif nm.begins_with("Lash"):
			lash_cards = true
		elif nm.begins_with("Brows"):
			var bm := mesh.surface_get_material(0) if mesh.get_surface_count() > 0 else null
			if bm == null or not bm.resource_name.to_lower().begins_with("kit_"): brow_mesh = mesh
		if nm.begins_with("Lips"):
			lips = _aabb(mesh)
			has_lips = true
		elif nm.begins_with("Body_Head") or nm == "Head" or nm == "HeadKit":
			for s in mesh.get_surface_count():
				var mat := mesh.surface_get_material(s)
				if mat and mat.resource_name.to_lower().begins_with("lips"):
					lips = _aabb(mesh, s)
					has_lips = true
	if not (eyes.has("L") and eyes.has("R")): return {}
	var l: AABB = eyes.L
	var r: AABB = eyes.R
	var cl := l.get_center()
	var cr := r.get_center()
	# eyeball centre: sclera sphere (x/y from the box; z = front - radius, the iris disc may poke out in front)
	var rad := (l.size.x + r.size.x) * 0.25
	cl.z = l.end.z - rad
	cr.z = r.end.z - rad
	var half := absf(cl.x - cr.x) * 0.5
	if half < 0.005: return {}
	var k := EYE_X / half
	var fr := {"L": cl, "R": cr, "rad": rad, "cx": (cl.x + cr.x) * 0.5, "cy": (cl.y + cr.y) * 0.5, "cz": (cl.z + cr.z) * 0.5, "k": k, "kit": kit}
	fr.eye_r = rad * k
	if kit:   # eye/face kit sockets: opening angles A ≈ 39°, Hu 15.8°, Hl 21° (sockets_<build>.json eye_params)
		fr.lid_y = 0.27; fr.low_y = -0.49; fr.open_w = 0.71; fr.open_dx = 0.0; fr.lid_tilt = 0.06   # round 6: A 45.5, Hu 15.5, Hl 29.5
	else:     # v2 body eyes (big glossy spheres in a wide opening)
		fr.lid_y = 0.36; fr.low_y = -0.40; fr.open_w = 0.80; fr.open_dx = 0.0; fr.lid_tilt = 0.04
	if has_lips:
		var mc := lips.get_center()
		fr.mouth_c = Vector2((mc.x - fr.cx) * k, (mc.y - fr.cy) * k)
		fr.mouth_w = maxf(lips.size.x * 0.5 * k, 0.01)
	else:
		fr.mouth_c = Vector2(0.0, -0.084)
		fr.mouth_w = 0.03
	fr.nose_tip = Vector2(0.0, (fr.mouth_c as Vector2).y * 0.55)
	fr.paint_lash = not lash_cards
	if brow_mesh != null:   # body-style brow strip: only its PLACE is used, the brow itself is painted on the skin (12 shapes)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for s in brow_mesh.get_surface_count():
			for p: Vector3 in brow_mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var q := Vector2(absf(p.x - float(fr.cx)) * k, (p.y - float(fr.cy)) * k)
				lo = lo.min(q); hi = hi.max(q)
		if hi.x > lo.x:
			var e_w: float = 2.0 * float(fr.open_w) * float(fr.eye_r)        # eye opening width E
			fr.brow_c = Vector2((lo.x + hi.x) * 0.5 - 0.1 * float(fr.eye_r), (lo.y + hi.y) * 0.5 - 0.5 * float(fr.eye_r))
			fr.brow_size = Vector2((hi.x - lo.x) * 0.5 * 0.95, 0.8 * e_w)
			fr.brow_tilt = 0.10
	fr.key = "v2|%.4f|%.4f|%.4f|%.4f" % [fr.cx, fr.cy, fr.k, rad]
	return fr

## Rebuilds the mesh once (cached): UV2 = face coords (or strip coords for the body's Brows/Liner) + eye-shape blend shapes.
static func _prepare(mi: MeshInstance3D, fr: Dictionary) -> void:
	var src := _src_mesh(mi)
	if not (src is ArrayMesh): return
	var key := "%d|%s" % [src.get_instance_id(), fr.key]
	if _prep_cache.has(key):
		if mi.mesh != _prep_cache[key]:
			mi.set_meta("fc_src", src)
			_swap_mesh(mi, _prep_cache[key])
		return
	if _no_rebuild():            # headless / dummy renderer: mesh arrays are not readable; keep the source mesh (nothing is drawn anyway)
		_prep_cache[key] = src
		return
	var nm := String(mi.name)
	var kind := "face"
	if nm.begins_with("Eye") or nm.begins_with("Cornea") or nm.begins_with("Catchlight"): kind = "eyeball"
	elif nm.begins_with("Brows") or nm == "Liner":
		var m0 := src.surface_get_material(0)
		if m0 == null or not m0.resource_name.to_lower().begins_with("kit_"): kind = "strip"
	var am := src as ArrayMesh
	var out := ArrayMesh.new()
	out.blend_shape_mode = am.blend_shape_mode
	var names: Array = []
	for i in am.get_blend_shape_count(): names.append(String(am.get_blend_shape_name(i)))
	var new_keys: Array = []
	for k in (["eye_size"] if kind == "eyeball" else EYE_KEYS):
		if not k in names: new_keys.append(k)
	for n in names + new_keys: out.add_blend_shape(StringName(n))
	var skin_keys := {}          # welded positions of the skin surfaces (to find the lip border)
	if kind == "face":
		for s in am.get_surface_count():
			var m0 := am.surface_get_material(s)
			if m0 and m0.resource_name.to_lower().begins_with("skin"):
				for p: Vector3 in am.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]: skin_keys[Vector3i((p * 20000.0).round())] = true
	for s in am.get_surface_count():
		var arr := am.surface_get_arrays(s)
		if arr.size() != Mesh.ARRAY_MAX or arr[Mesh.ARRAY_VERTEX] == null:
			_prep_cache[key] = src      # unreadable surface: never swap in a broken mesh
			return
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var smat := am.surface_get_material(s)
		if kind == "face" and smat and smat.resource_name.to_lower().begins_with("lips") and not skin_keys.is_empty():
			_lip_fade(arr, skin_keys)
		var bs: Array = am.surface_get_blend_shape_arrays(s) if names.size() > 0 else []
		if bs.size() != names.size():
			_prep_cache[key] = src      # blend shapes could not be read back: keep the source mesh
			return
		if kind == "eyeball":
			var e2 := PackedVector2Array()
			e2.resize(verts.size())
			for vi in verts.size():
				var left: bool = verts[vi].x > float(fr.cx)
				var ec: Vector3 = fr.L if left == (fr.L.x > fr.cx) else fr.R
				e2[vi] = Vector2((verts[vi].x - ec.x) * (1.0 if left else -1.0), verts[vi].y - ec.y) / float(fr.rad)
			arr[Mesh.ARRAY_TEX_UV2] = e2
		if kind == "strip": arr[Mesh.ARRAY_TEX_UV2] = _strip_coords(verts, fr)
		elif kind == "face": arr[Mesh.ARRAY_TEX_UV2] = _face_coords(verts, fr)
		for k in new_keys:
			var nv := PackedVector3Array()
			nv.resize(verts.size())
			for vi in verts.size():
				nv[vi] = verts[vi] + _eye_delta(verts[vi], k, fr, kind == "eyeball")
			var sa := []
			sa.resize(Mesh.ARRAY_MAX)
			sa[Mesh.ARRAY_VERTEX] = nv
			sa[Mesh.ARRAY_NORMAL] = arr[Mesh.ARRAY_NORMAL]
			if arr[Mesh.ARRAY_TANGENT] != null: sa[Mesh.ARRAY_TANGENT] = arr[Mesh.ARRAY_TANGENT]
			bs.append(sa)
		var fmt := am.surface_get_format(s)
		var flags := fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		for c in 4:
			var sh: int = Mesh.ARRAY_FORMAT_CUSTOM_BASE + c * Mesh.ARRAY_FORMAT_CUSTOM_BITS
			flags |= fmt & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << sh)
		out.add_surface_from_arrays(am.surface_get_primitive_type(s), arr, bs, {}, flags)
		out.surface_set_material(s, am.surface_get_material(s))
		out.surface_set_name(s, am.surface_get_name(s))
	out.resource_name = am.resource_name
	if out.get_surface_count() != am.get_surface_count():
		_prep_cache[key] = src          # rebuild failed part-way: keep the source mesh (materials still apply)
		return
	_prep_cache[key] = out
	mi.set_meta("fc_src", src)
	_swap_mesh(mi, out)

## Kill switch: false = never touch a mesh (materials only; makeup/brow/eye-shape layers that need face coords stay off).
static var rebuild_meshes := true

static func _no_rebuild() -> bool:
	return not rebuild_meshes or DisplayServer.get_name() == "headless"

## Swap the mesh but keep the instance's blend-shape weights (names are preserved; new keys are appended).
static func _swap_mesh(mi: MeshInstance3D, mesh: Mesh) -> void:
	var w := {}
	var old := mi.mesh as ArrayMesh
	if old:
		for i in old.get_blend_shape_count(): w[String(old.get_blend_shape_name(i))] = mi.get_blend_shape_value(i)
	mi.mesh = mesh
	if mesh is ArrayMesh:
		for i in (mesh as ArrayMesh).get_blend_shape_count():
			var n := String((mesh as ArrayMesh).get_blend_shape_name(i))
			if w.has(n): mi.set_blend_shape_value(i, w[n])

static func _face_coords(verts: PackedVector3Array, fr: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(verts.size())
	var k: float = fr.k
	var back: float = fr.cz - 1.5 * float(fr.rad)
	for i in verts.size():
		var p := verts[i]
		var x := (p.x - float(fr.cx)) * k
		if p.z < back: x += 10.0       # back of the head: outside every mask
		out[i] = Vector2(x, (p.y - float(fr.cy)) * k)
	return out

## Body Brows/Liner strips: U inner->outer per side, V bottom->top across the strip (distance from a fitted quadratic centre line).
static func _strip_coords(verts: PackedVector3Array, fr: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(verts.size())
	var cx: float = fr.cx
	for side: float in [1.0, -1.0]:
		var idx: Array = []
		var xmin := INF
		var xmax := -INF
		for i in verts.size():
			var dx: float = (verts[i].x - cx) * side
			if dx > 0.0:
				idx.append(i)
				xmin = minf(xmin, dx); xmax = maxf(xmax, dx)
		if idx.size() < 3: continue
		# least squares y = a + b u + c u^2
		var s0 := 0.0; var s1 := 0.0; var s2 := 0.0; var s3 := 0.0; var s4 := 0.0
		var t0 := 0.0; var t1 := 0.0; var t2 := 0.0
		var us := {}
		for i in idx:
			var uu: float = ((verts[i].x - cx) * side - xmin) / maxf(xmax - xmin, 1e-5)
			us[i] = uu
			var y: float = verts[i].y
			s0 += 1.0; s1 += uu; s2 += uu * uu; s3 += uu * uu * uu; s4 += uu * uu * uu * uu
			t0 += y; t1 += y * uu; t2 += y * uu * uu
		var mtx := Basis(Vector3(s0, s1, s2), Vector3(s1, s2, s3), Vector3(s2, s3, s4))
		var co := Vector3(t0 / s0, 0, 0)
		if absf(mtx.determinant()) > 1e-12: co = mtx.inverse() * Vector3(t0, t1, t2)
		var rmax := 1e-5
		for i in idx:
			var uu: float = us[i]
			rmax = maxf(rmax, absf(verts[i].y - (co.x + co.y * uu + co.z * uu * uu)))
		for i in idx:
			var uu: float = us[i]
			out[i] = Vector2(uu, 0.5 + 0.5 * (verts[i].y - (co.x + co.y * uu + co.z * uu * uu)) / rmax)
	return out

## Lip surfaces: COLOR.a = 0 on the border with the skin surface, 1 two edge-rings inside (soft lip edge in face_skin lip_mode).
static func _lip_fade(arr: Array, skin_keys: Dictionary) -> void:
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n := verts.size()
	var cols := PackedColorArray()
	if arr[Mesh.ARRAY_COLOR] != null: cols = arr[Mesh.ARRAY_COLOR]
	if cols.size() != n:
		cols.resize(n)
		cols.fill(Color.WHITE)
	for i in n:
		var c0 := cols[i]
		c0.a = 1.0
		cols[i] = c0
	var ids := PackedInt32Array()       # welded vertex id per vertex
	ids.resize(n)
	var weld := {}
	var depth: Array = []
	for i in n:
		var key := Vector3i((verts[i] * 20000.0).round())
		if not weld.has(key):
			weld[key] = depth.size()
			depth.append(0 if skin_keys.has(key) else -1)
		ids[i] = weld[key]
	var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var adj: Array = []
	adj.resize(depth.size())
	for i in adj.size(): adj[i] = []
	for t in range(0, indices.size() - 2, 3):
		for e in 3:
			var a: int = ids[indices[t + e]]
			var b: int = ids[indices[t + (e + 1) % 3]]
			adj[a].append(b); adj[b].append(a)
	var front: Array = []
	for i in depth.size():
		if depth[i] == 0: front.append(i)
	if front.is_empty():
		pass   # no shared border found: keep the lips fully coloured
	else:
		for ring in [1, 2]:
			var nxt: Array = []
			for a in front:
				for b in adj[a]:
					if depth[b] < 0:
						depth[b] = ring
						nxt.append(b)
			front = nxt
		for i in n:
			var d: int = depth[ids[i]]
			var cc := cols[i]
			cc.a = 1.0 if d < 0 else minf(d * 0.75, 1.0)
			cols[i] = cc
	arr[Mesh.ARRAY_COLOR] = cols

## Hair without the hair kit's root->tip UV: bake UV2.y = 0 (top) .. 1 (bottom) from bind-pose height, once per source mesh.
static func _prepare_hair(mi: MeshInstance3D) -> void:
	var src := _src_mesh(mi)
	if not (src is ArrayMesh): return
	var key := "%d|hair" % src.get_instance_id()
	if not _prep_cache.has(key) and _no_rebuild():
		_prep_cache[key] = src
	if not _prep_cache.has(key):
		var am := src as ArrayMesh
		var box := _aabb(am)
		var out := ArrayMesh.new()
		out.blend_shape_mode = am.blend_shape_mode
		for i in am.get_blend_shape_count(): out.add_blend_shape(am.get_blend_shape_name(i))
		for s in am.get_surface_count():
			var arr := am.surface_get_arrays(s)
			if arr.size() != Mesh.ARRAY_MAX or arr[Mesh.ARRAY_VERTEX] == null: continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv2 := PackedVector2Array()
			uv2.resize(verts.size())
			for vi in verts.size():
				uv2[vi] = Vector2(0.0, clampf((box.end.y - verts[vi].y) / maxf(box.size.y, 1e-4), 0.0, 1.0))
			arr[Mesh.ARRAY_TEX_UV2] = uv2
			var fmt := am.surface_get_format(s)
			var flags := fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			for c in 4:
				var sh: int = Mesh.ARRAY_FORMAT_CUSTOM_BASE + c * Mesh.ARRAY_FORMAT_CUSTOM_BITS
				flags |= fmt & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << sh)
			var hbs: Array = am.surface_get_blend_shape_arrays(s) if am.get_blend_shape_count() > 0 else []
			if hbs.size() != am.get_blend_shape_count(): continue
			out.add_surface_from_arrays(am.surface_get_primitive_type(s), arr, hbs, {}, flags)
			var os := out.get_surface_count() - 1
			out.surface_set_material(os, am.surface_get_material(s))
			out.surface_set_name(os, am.surface_get_name(s))
		out.resource_name = am.resource_name
		_prep_cache[key] = out if out.get_surface_count() == am.get_surface_count() else src
	if mi.mesh != _prep_cache[key]:
		mi.set_meta("fc_src", src)
		mi.mesh = _prep_cache[key]

## Eye-shape deformation (bind space, metres). Soft fields about each eye centre in the frontal plane.
static func _eye_delta(p: Vector3, key: String, fr: Dictionary, eyeball: bool) -> Vector3:
	var d := Vector3.ZERO
	var R: float = fr.rad
	for side: float in [1.0, -1.0]:
		var c: Vector3 = fr.L if (side > 0.0) == (fr.L.x > fr.cx) else fr.R
		if eyeball:
			if key == "eye_size" and (p.x - float(fr.cx)) * side > 0.0: d += (p - c) * 0.10
			continue
		var dx: float = p.x - c.x
		var dy: float = p.y - c.y
		var ox: float = dx * side
		var r2: float = sqrt(dx * dx + dy * dy)
		var gate: float = smoothstep(c.z - 0.4 * R, c.z + 0.3 * R, p.z)
		var w: float = (1.0 - smoothstep(0.95 * R, 2.0 * R, r2)) * gate
		if w <= 0.0: continue
		var nox: float = ox
		var ndy: float = dy
		match key:
			"es_round":
				ndy = dy * (1.0 + 0.22 * w); nox = ox * (1.0 - 0.05 * w)
			"es_up", "es_down":
				var a: float = deg_to_rad(15.0 if key == "es_up" else -13.0) * w
				nox = ox * cos(a) - dy * sin(a); ndy = ox * sin(a) + dy * cos(a)
			"es_hooded":
				ndy = dy - 0.20 * R * w * smoothstep(-0.1 * R, 0.3 * R, dy) * (1.0 - smoothstep(0.8 * R, 1.5 * R, dy))
			"es_mono":
				if dy > 0.0: ndy = dy * (1.0 - 0.26 * w)
				var a: float = deg_to_rad(6.0) * w
				var tx: float = nox * cos(a) - ndy * sin(a)
				ndy = nox * sin(a) + ndy * cos(a); nox = tx
			"es_wide":
				nox = ox * (1.0 + 0.21 * w); ndy = dy * (1.0 + 0.05 * w)
			"eye_size":
				nox = ox * (1.0 + 0.10 * w); ndy = dy * (1.0 + 0.10 * w)
			"fc_low_lid":     # lower lid ~1 mm down (below the eye centre line, fading out above it): a more open, younger eye
				ndy = dy - 0.032 * R * w * (1.0 - smoothstep(-0.25 * R, 0.15 * R, dy))
		d.x += (nox - ox) * side
		d.y += ndy - dy
	return d
