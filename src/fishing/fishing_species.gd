class_name FishingSpecies
extends RefCounted
## Fishing rules in one place, pure data + pure functions (headless-testable):
## species table, rods, baits, water kinds, time-of-day buckets, the catch roll and size roll.
##
## Rule summary (see README.md):
##   tier cap  = min(rod tier, max(1, bait tier) + pool bonus)
##   no bait   = tier-1 fish only, slower bites
##   rare pool = +1 tier over your bait (+2 for event pools), never below cap-1, top tier = 65% (75%) of catches
##   bait is consumed only when a fish is landed.

# ------------------------------------------------------------------------------ rods
## item id -> {tier, level (Fishing level needed to use), name}
const RODS := {
	"fishing_rod": {"tier": 1, "level": 1, "name": "Worn"},
	"fishing_rod_copper": {"tier": 2, "level": 3, "name": "Copper"},
	"fishing_rod_iron": {"tier": 3, "level": 6, "name": "Iron"},
	"fishing_rod_gold": {"tier": 4, "level": 10, "name": "Gold"},
	"fishing_rod_starsteel": {"tier": 5, "level": 15, "name": "Starsteel"},
}
const ROD_LEVEL := {1: 1, 2: 3, 3: 6, 4: 10, 5: 15}

# ------------------------------------------------------------------------------ baits
## Ordered worst -> best. tier = highest fish tier this bait can attract.
## bite = multiplier on the wait for a bite; rare = small bias toward rarer fish; size = size bonus.
const BAITS := [
	{"id": "worm", "tier": 1, "bite": 0.85, "rare": 0.00, "size": 0.03, "color": Color("d98a7a")},
	{"id": "cricket", "tier": 2, "bite": 0.80, "rare": 0.10, "size": 0.05, "color": Color("8f9a4a")},
	{"id": "glow_grub", "tier": 3, "bite": 0.75, "rare": 0.20, "size": 0.08, "color": Color("9be36a")},
	{"id": "star_lure", "tier": 4, "bite": 0.70, "rare": 0.30, "size": 0.10, "color": Color("ffd75e")},
	{"id": "moonbait", "tier": 5, "bite": 0.65, "rare": 0.45, "size": 0.12, "color": Color("a9b8ff")},
]
const NO_BAIT_BITE := 1.6

# ------------------------------------------------------------------------------ species
## where: list of water kinds (lake, river, pond, waterfall)
## time:  list of buckets (dawn, day, dusk, night) the fish bites in; [] = any time
## pref:  {bucket_or_weather: multiplier} soft preferences (e.g. rain makes trout bite more)
## weather_only: [] = any weather, else only in these weathers
## size:  [min_cm, max_cm]; stars: rarity 1..5; weight: base frequency
## diff:  reel difficulty 0..1 inside its tier; colors for the procedural fallback model + UI
const FISH := [
	{"id": "minnow", "name": "Minnow", "tier": 1, "stars": 1, "weight": 40.0, "where": ["lake", "river", "pond", "waterfall"],
		"time": [], "pref": {}, "size": [5.0, 12.0], "diff": 0.10, "xp": 8,
		"body": Color("b9c7cf"), "belly": Color("eef3f5"), "fin": Color("8ea3ae"), "shape": "slim"},
	{"id": "perch", "name": "Perch", "tier": 1, "stars": 1, "weight": 30.0, "where": ["lake", "river", "pond"],
		"time": ["dawn", "day", "dusk"], "pref": {"rain": 1.3}, "size": [15.0, 35.0], "diff": 0.22, "xp": 10,
		"body": Color("c8b64a"), "belly": Color("f2e6b0"), "fin": Color("e0703c"), "shape": "perch"},
	{"id": "carp", "name": "Carp", "tier": 1, "stars": 2, "weight": 22.0, "where": ["lake", "pond"],
		"time": [], "pref": {"dusk": 1.3}, "size": [30.0, 80.0], "diff": 0.30, "xp": 13,
		"body": Color("c8a45a"), "belly": Color("f0dcae"), "fin": Color("a7773f"), "shape": "round"},
	{"id": "trout", "name": "Trout", "tier": 2, "stars": 2, "weight": 26.0, "where": ["river", "waterfall", "lake"],
		"time": [], "pref": {"dawn": 1.5, "rain": 1.8, "storm": 1.4, "lake": 0.5}, "size": [25.0, 60.0], "diff": 0.35, "xp": 18,
		"body": Color("9fae7a"), "belly": Color("f3d6c6"), "fin": Color("7c8a5c"), "shape": "slim"},
	{"id": "bass", "name": "Bass", "tier": 2, "stars": 2, "weight": 24.0, "where": ["lake", "pond", "river"],
		"time": ["dawn", "day", "dusk"], "pref": {"cloudy": 1.3, "river": 0.5}, "size": [25.0, 65.0], "diff": 0.45, "xp": 20,
		"body": Color("6f8f4e"), "belly": Color("e4e8c0"), "fin": Color("55703a"), "shape": "perch"},
	{"id": "salmon", "name": "Salmon", "tier": 3, "stars": 3, "weight": 16.0, "where": ["river", "waterfall"],
		"time": [], "pref": {"dawn": 1.8, "dusk": 1.8, "rain": 1.5}, "size": [50.0, 110.0], "diff": 0.45, "xp": 32,
		"body": Color("e58a6a"), "belly": Color("fbd9c8"), "fin": Color("b86246"), "shape": "slim"},
	{"id": "catfish", "name": "Catfish", "tier": 3, "stars": 3, "weight": 14.0, "where": ["lake", "pond", "river"],
		"time": [], "pref": {"night": 2.5, "dusk": 1.6, "dawn": 0.8, "day": 0.5, "rain": 2.0, "storm": 2.4, "fog": 1.4}, "size": [40.0, 130.0], "diff": 0.55, "xp": 36,
		"body": Color("6d6a5c"), "belly": Color("d9d2b8"), "fin": Color("4e4b40"), "shape": "catfish"},
	{"id": "koi", "name": "Koi", "tier": 4, "stars": 4, "weight": 9.0, "where": ["pond", "lake", "waterfall"],
		"time": ["dawn", "day", "dusk"], "pref": {"pond": 2.0, "clear": 1.3, "rainbow": 2.0}, "size": [35.0, 90.0], "diff": 0.50, "xp": 55,
		"body": Color("f08a3c"), "belly": Color("fff4e8"), "fin": Color("ffffff"), "shape": "koi"},
	{"id": "sturgeon", "name": "Sturgeon", "tier": 4, "stars": 4, "weight": 8.0, "where": ["lake", "river"],
		"time": [], "pref": {"night": 1.5, "fog": 1.8}, "size": [90.0, 220.0], "diff": 0.65, "xp": 62,
		"body": Color("7d8c99"), "belly": Color("dfe6ea"), "fin": Color("5c6a75"), "shape": "sturgeon"},
	{"id": "moonfish", "name": "Moonfish", "tier": 5, "stars": 5, "weight": 5.0, "where": ["lake", "waterfall", "pond"],
		"time": ["night"], "pref": {"clear": 1.5}, "size": [30.0, 70.0], "diff": 0.70, "xp": 95,
		"body": Color("a9b8ff"), "belly": Color("eef1ff"), "fin": Color("7d8ff0"), "shape": "moon", "glow": Color("9fb4ff")},
	{"id": "sunscale", "name": "Sunscale", "tier": 5, "stars": 5, "weight": 2.5, "where": ["river", "waterfall", "lake"],
		"time": ["day"], "weather_only": ["clear", "rainbow", "windy"], "pref": {"rainbow": 3.0}, "size": [40.0, 95.0], "diff": 0.80, "xp": 120,
		"body": Color("ffc23d"), "belly": Color("fff0b8"), "fin": Color("ff8a2a"), "shape": "sun", "glow": Color("ffcf55")},
]
const TIER_WEIGHT := {1: 1.0, 2: 0.85, 3: 0.7, 4: 0.55, 5: 0.45}
const RARITY := {1: "Common", 2: "Uncommon", 3: "Rare", 4: "Epic", 5: "Legendary"}
const RARITY_COLORS := {1: Color("8fbf6a"), 2: Color("5fa8d8"), 3: Color("b07ad8"), 4: Color("f2b33d"), 5: Color("ff7a8a")}
const WATER_NAMES := {"lake": "Lake", "river": "River", "pond": "Pond", "waterfall": "Waterfall Pool"}

static var _by_id: Dictionary = {}

static func get_fish(id: String) -> Dictionary:
	if _by_id.is_empty():
		for f in FISH:
			_by_id[f.id] = f
	return _by_id.get(id, {})

static func ids() -> Array:
	return FISH.map(func(f): return f.id)

static func is_fish(id: String) -> bool:
	return not get_fish(id).is_empty()

# ------------------------------------------------------------------------------ rods / bait
static func rod_tier(item_id: String) -> int:
	return int(RODS.get(item_id, {}).get("tier", 0))

static func bait(id: String) -> Dictionary:
	for b in BAITS:
		if b.id == id: return b
	return {}

static func bait_tier(id: String) -> int:
	return int(bait(id).get("tier", 0))

static func bait_ids() -> Array:
	return BAITS.map(func(b): return b.id)

## Name of the cheapest bait that reaches `tier` (for hints like "needs Glow Grub").
static func bait_for_tier(tier: int) -> String:
	for b in BAITS:
		if int(b.tier) >= tier: return b.id
	return BAITS[BAITS.size() - 1].id

## Highest fish tier you can hook with this setup.
static func tier_cap(rod_t: int, bait_t: int, pool_bonus: int) -> int:
	return clampi(mini(rod_t, maxi(1, bait_t) + pool_bonus), 1, 5)

static func bite_multiplier(rod_t: int, bait_t: int, in_pool: bool, at_spot: bool) -> float:
	var m := NO_BAIT_BITE
	if bait_t > 0:
		m = float(BAITS[clampi(bait_t - 1, 0, BAITS.size() - 1)].bite)
	m *= 1.0 - (rod_t - 1) * 0.06
	if in_pool: m *= 0.6
	elif at_spot: m *= 0.8
	return m

# ------------------------------------------------------------------------------ time / weather
## "dawn" 5-8, "day" 8-18, "dusk" 18-21, "night" 21-5
static func time_bucket(hour: float) -> String:
	if hour >= 5.0 and hour < 8.0: return "dawn"
	if hour >= 8.0 and hour < 18.0: return "day"
	if hour >= 18.0 and hour < 21.0: return "dusk"
	return "night"

static func normalize_weather(w: String) -> String:
	w = w.to_lower()
	if w in ["rain", "rainy", "drizzle", "showers"]: return "rain"
	if w in ["storm", "stormy", "thunderstorm", "thunder"]: return "storm"
	if w in ["fog", "foggy", "mist", "misty"]: return "fog"
	if w in ["cloudy", "overcast", "clouds", "partly_cloudy", "partlycloudy"]: return "cloudy"
	if w in ["windy", "wind", "breezy"]: return "windy"
	if w in ["rainbow"]: return "rainbow"
	return "clear"

# ------------------------------------------------------------------------------ the roll
## Species that can bite here and now (ignores tier).
static func available(water: String, bucket: String, weather: String) -> Array:
	var out := []
	for f in FISH:
		if not (water in f.where): continue
		if not f.time.is_empty() and not (bucket in f.time): continue
		var wo: Array = f.get("weather_only", [])
		if not wo.is_empty() and not (weather in wo): continue
		out.append(f)
	return out

## ctx: {water, hour, weather, rod_tier, bait_tier, pool_bonus}
## Returns {fish: Dictionary, weights: Array[[id, w]], cap: int}. Pure; pass an rng for determinism.
static func odds(ctx: Dictionary) -> Dictionary:
	var water: String = ctx.get("water", "lake")
	var bucket := time_bucket(float(ctx.get("hour", 12.0)))
	var weather := normalize_weather(String(ctx.get("weather", "clear")))
	var rod_t: int = int(ctx.get("rod_tier", 1))
	var bait_t: int = int(ctx.get("bait_tier", 0))
	var pool: int = int(ctx.get("pool_bonus", 0))
	var cap := tier_cap(rod_t, bait_t, pool)
	var rare_bias: float = float(bait(BAITS[clampi(bait_t - 1, 0, 4)].id).rare) if bait_t > 0 else 0.0
	var floor_t := maxi(1, cap - 1) if pool > 0 else 1
	var sp_mult: Dictionary = ctx.get("species_mult", {})
	var ext: Dictionary = ctx.get("weather_mult", {})     # Weather team's per-fish multipliers (replace ours)
	var cands := available(water, bucket, weather).filter(func(f): return int(f.tier) <= cap)
	if pool > 0:
		var high := cands.filter(func(f): return int(f.tier) >= floor_t)
		if not high.is_empty(): cands = high
	var weights := []
	for f in cands:
		var w: float = float(f.weight) * float(TIER_WEIGHT[int(f.tier)])
		var pref: Dictionary = f.pref
		var wm: float = float(ext.get(f.id, 1.0)) if not ext.is_empty() else float(pref.get(weather, 1.0))
		w *= float(pref.get(bucket, 1.0)) * wm * float(pref.get(water, 1.0))
		w *= 1.0 + rare_bias * (int(f.tier) - 1)
		if pool > 0 and int(f.stars) >= 4: w *= 1.5
		w *= float(sp_mult.get(f.id, 1.0))        # SPEC v23 pool type bias (FishingPoolTypes)
		weights.append([f.id, w])
	# Pools: the highest tier you can reach gets a fixed share of the odds (65%, event pools 75%),
	# so casting into one means "a better fish by default", not just a nudge.
	if pool > 0:
		var top_t := 0
		for f in cands: top_t = maxi(top_t, int(f.tier))
		var top := 0.0
		var rest := 0.0
		for i in cands.size():
			if int(cands[i].tier) == top_t: top += weights[i][1]
			else: rest += weights[i][1]
		var share := 0.65 if pool == 1 else 0.75
		if top > 0.0 and rest > 0.0:
			var k := share / (1.0 - share) * rest / top
			for i in cands.size():
				if int(cands[i].tier) == top_t: weights[i][1] *= k
	return {"weights": weights, "cap": cap, "bucket": bucket, "weather": weather}

static func roll(ctx: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var o := odds(ctx)
	var ws: Array = o.weights
	if ws.is_empty():
		return get_fish("minnow")
	var total := 0.0
	for w in ws: total += w[1]
	var r := rng.randf() * total
	for w in ws:
		r -= w[1]
		if r <= 0.0:
			return get_fish(w[0])
	return get_fish(ws[ws.size() - 1][0])

## Size in cm. Small fish are common; bait + pools push toward trophies.
static func roll_size(fish: Dictionary, bait_t: int, in_pool: bool, rng: RandomNumberGenerator = null) -> float:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var bonus := 0.0
	if bait_t > 0: bonus += float(BAITS[clampi(bait_t - 1, 0, 4)].size)
	if in_pool: bonus += 0.12
	var t := pow(rng.randf(), 1.7 - bonus * 2.0)
	t = clampf(t + rng.randf_range(-0.04, 0.04) + bonus * 0.5, 0.0, 1.0)
	var s: Array = fish.size
	return snappedf(lerpf(float(s[0]), float(s[1]), t), 0.1)

## 0..1 where this size sits in the species range (for "trophy" flair + XP).
static func size_quality(fish: Dictionary, size_cm: float) -> float:
	var s: Array = fish.size
	return clampf(inverse_lerp(float(s[0]), float(s[1]), size_cm), 0.0, 1.0)

static func xp_for(fish: Dictionary, size_cm: float, in_pool: bool) -> int:
	var q := size_quality(fish, size_cm)
	return int(round(float(fish.xp) * (1.0 + q * 0.5) * (1.25 if in_pool else 1.0)))

## Reel difficulty 0..1 from fish tier + species difficulty.
static func reel_difficulty(fish: Dictionary) -> float:
	return clampf((int(fish.tier) - 1) * 0.18 + float(fish.diff) * 0.35, 0.0, 1.0)

static func stars_text(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(maxi(0, 5 - n))

static func format_size(cm: float) -> String:
	if cm >= 100.0:
		return "%.2f m" % (cm / 100.0)
	return "%.1f cm" % cm
