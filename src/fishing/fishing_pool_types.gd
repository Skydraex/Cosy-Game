extends RefCounted
## SPEC v23 pool types. Pure data: each bubbling pool has a type that sets
##   - how it LOOKS (bubble rate/size/speed/jitter, ring tint): the bubbles hint at the fish inside,
##   - what BITES (species multipliers on top of the normal catch rules, a size nudge),
##   - how the FIGHT feels (FishingReelSim: pattern override, how often the fish turns, how often it darts).
## The fight rules themselves never change; only how the fish moves.
## Normal pools roll a type by water kind (POOL_TYPE_WEIGHTS). Special pools pass `ptype` to spawn_special_pool
## (Content's rare Moonscale Shoal = "rare", Events' golden pools = "golden").

const TYPES := {
	# Quick, small, darting bubbles that pop up all over the ring: slim, fast fish.
	"darting": {
		"name": "Quickwater Riffle", "tint": Color("7fe7ff"), "radius": 1.7,
		"bubbles": {"rate": 34, "size": 0.02, "rise": 1.6, "jitter": 1.0, "burst": 0.18, "spread": 0.9},
		"species": {"minnow": 1.6, "perch": 1.4, "trout": 2.2, "salmon": 2.0, "sunscale": 1.5},
		"size_bonus": 0.0,
		"fight": {"pattern": "", "turn_mult": 1.4, "dart_mult": 1.5},
		"finds_mult": 0.6,
		"hint": "Quick little bubbles: something fast is darting about.",
	},
	# Big, slow, lazy bubbles that well up from the bottom: heavy fish.
	"heavy": {
		"name": "Deep Boil", "tint": Color("8fc9b8"), "radius": 2.1,
		"bubbles": {"rate": 7, "size": 0.045, "rise": 0.55, "jitter": 0.15, "burst": 0.0, "spread": 0.55},
		"species": {"carp": 2.0, "catfish": 2.4, "sturgeon": 2.4, "bass": 1.5},
		"size_bonus": 0.10,
		"fight": {"pattern": "lazy", "turn_mult": 0.8, "dart_mult": 0.7},
		"finds_mult": 1.4,     # heavy things settle on the bottom here
		"hint": "Big slow bubbles: something heavy is down there.",
	},
	# Fine glittering bubbles in lazy spirals: the pretty, showy fish.
	"glimmer": {
		"name": "Glimmer Ring", "tint": Color("ffd9f2"), "radius": 1.9,
		"bubbles": {"rate": 18, "size": 0.028, "rise": 0.9, "jitter": 0.35, "burst": 0.0, "spread": 0.7, "spiral": 1.0},
		"species": {"koi": 2.4, "moonfish": 1.8, "sunscale": 1.6, "salmon": 1.2},
		"size_bonus": 0.0,
		"fight": {"pattern": "sweep", "turn_mult": 1.0, "dart_mult": 0.6},
		"finds_mult": 0.8,
		"hint": "Glittering spirals: something beautiful circles below.",
	},
	# Content Systems' rare family pool (SPEC v19.1), Moonscale Shoal.
	"rare": {
		"name": "Moonscale Shoal", "tint": Color("b9a8ff"), "radius": 2.4,
		"bubbles": {"rate": 22, "size": 0.03, "rise": 0.8, "jitter": 0.4, "burst": 0.1, "spread": 0.8, "spiral": 0.6},
		"species": {"moonfish": 1.6, "sturgeon": 1.3, "koi": 1.3},
		"size_bonus": 0.08,
		"fight": {"pattern": "feint", "turn_mult": 1.15, "dart_mult": 1.2},
		"finds_mult": 0.5,
		"hint": "Silver rings rising slowly: a rare shoal.",
	},
	# Events' golden pools.
	"golden": {
		"name": "Golden Shoal", "tint": Color("ffc94a"), "radius": 2.6,
		"bubbles": {"rate": 26, "size": 0.03, "rise": 1.0, "jitter": 0.5, "burst": 0.1, "spread": 0.85},
		"species": {},
		"size_bonus": 0.05,
		"fight": {"pattern": "", "turn_mult": 1.0, "dart_mult": 1.0},
		"finds_mult": 1.0,
		"hint": "Golden bubbles: the fish are eager today.",
	},
}

## Normal pools: type weights by water kind.
const POOL_TYPE_WEIGHTS := {
	"river": {"darting": 5.0, "heavy": 2.0, "glimmer": 1.0},
	"waterfall": {"darting": 3.0, "heavy": 1.0, "glimmer": 3.0},
	"lake": {"darting": 2.0, "heavy": 4.0, "glimmer": 2.0},
	"pond": {"darting": 1.0, "heavy": 3.0, "glimmer": 3.0},
}

static func has(id: String) -> bool:
	return TYPES.has(id)

static func get_type(id: String) -> Dictionary:
	return TYPES.get(id, TYPES.darting)

## Default type for a pool kind (old saves / special pools without ptype).
static func default_for_kind(kind: String) -> String:
	match kind:
		"moon": return "rare"
		"golden": return "golden"
	return "glimmer"

static func pick_for_water(water: String, rng: RandomNumberGenerator) -> String:
	var ws: Dictionary = POOL_TYPE_WEIGHTS.get(water, POOL_TYPE_WEIGHTS.lake)
	var total := 0.0
	for k in ws: total += float(ws[k])
	var r := rng.randf() * total
	for k in ws:
		r -= float(ws[k])
		if r <= 0.0: return String(k)
	return String(ws.keys()[0])

static func species_mult(id: String) -> Dictionary:
	return (get_type(id).get("species", {}) as Dictionary).duplicate()

static func fight(id: String) -> Dictionary:
	return get_type(id).get("fight", {})

static func bubbles(id: String) -> Dictionary:
	return get_type(id).get("bubbles", {})

static func tint(id: String) -> Color:
	return get_type(id).get("tint", Color("62e6ff"))

static func display_name(id: String) -> String:
	return String(get_type(id).get("name", "Bubbling Pool"))
