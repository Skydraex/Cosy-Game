class_name WeatherData
extends RefCounted
## Static weather tables: per-state look parameters, labels/icons, fish + bug odds, and the
## deterministic daily forecast generator. No scene access here, so anything can call it.

const STATES := ["clear", "partly_cloudy", "overcast", "rain", "storm", "fog", "windy", "rainbow"]

## Look parameters each state blends towards (all 0..1).
##  cloud   sky cover (0.38 = a few fair-weather puffs, 1 = solid grey)
##  rain    rain amount (drives particles, splashes, ripples, wetting)
##  storm   thunder / lightning / heavier darkening
##  fog     ground fog banks + fog density
##  wind    gusts, leaves, foliage sway
##  rainbow rainbow arc opacity
##  beams   sunbeams through the clouds
const PARAMS := {
	"clear":         {"cloud": 0.36, "rain": 0.0, "storm": 0.0, "fog": 0.0,  "wind": 0.18, "rainbow": 0.0, "beams": 0.0},
	"partly_cloudy": {"cloud": 0.5,  "rain": 0.0, "storm": 0.0, "fog": 0.0,  "wind": 0.28, "rainbow": 0.0, "beams": 0.55},
	"overcast":      {"cloud": 0.86, "rain": 0.0, "storm": 0.0, "fog": 0.12, "wind": 0.32, "rainbow": 0.0, "beams": 0.0},
	"rain":          {"cloud": 0.9,  "rain": 0.55, "storm": 0.0, "fog": 0.18, "wind": 0.35, "rainbow": 0.0, "beams": 0.0},
	"storm":         {"cloud": 1.0,  "rain": 1.0, "storm": 1.0, "fog": 0.25, "wind": 0.75, "rainbow": 0.0, "beams": 0.0},
	"fog":           {"cloud": 0.62, "rain": 0.0, "storm": 0.0, "fog": 0.75, "wind": 0.06, "rainbow": 0.0, "beams": 0.25},
	"windy":         {"cloud": 0.55, "rain": 0.0, "storm": 0.0, "fog": 0.0,  "wind": 1.0,  "rainbow": 0.0, "beams": 0.3},
	"rainbow":       {"cloud": 0.5,  "rain": 0.0, "storm": 0.0, "fog": 0.05, "wind": 0.2,  "rainbow": 1.0, "beams": 1.0},
}
const PARAM_KEYS := ["cloud", "rain", "storm", "fog", "wind", "rainbow", "beams"]

const LABELS := {
	"clear": "Clear skies", "partly_cloudy": "Partly cloudy", "overcast": "Overcast", "rain": "Light rain",
	"storm": "Thunderstorm", "fog": "Misty", "windy": "Breezy", "rainbow": "Rainbow",
}
## Short friendly lines for toasts / NPC small-talk / the forecast board.
const BLURBS := {
	"clear": "Blue skies all round.",
	"partly_cloudy": "Fluffy clouds drifting by.",
	"overcast": "A soft grey sky.",
	"rain": "A gentle rain is falling. The crops will love it!",
	"storm": "A thunderstorm rolls over the hills. Cosy up!",
	"fog": "A thick morning mist lies over the valley.",
	"windy": "A breezy day. Leaves are dancing.",
	"rainbow": "A rainbow over the valley! Rare fish are biting.",
}

const ICON_DIR := "res://src/weather/icons/"

## Icon for a state; at night clear/partly use the moon versions.
static func icon_path(state: String, night := false) -> String:
	var n := state
	if night and state in ["clear", "partly_cloudy", "rainbow", "windy"]:
		n = "clear_night" if state != "partly_cloudy" else "partly_cloudy_night"
	return ICON_DIR + n + ".svg"

static func label(state: String) -> String:
	return LABELS.get(state, state.capitalize())

static func params(state: String) -> Dictionary:
	return PARAMS.get(state, PARAMS.clear)

static func is_wet_state(state: String) -> bool:
	return state == "rain" or state == "storm"

# ------------------------------------------------------------------------ fish + bug odds
## Weight multipliers by weather (1.0 = unchanged). Fishing/Gameplay multiply their roll weights.
const FISH_MULT := {
	"clear":         {"sunscale": 1.5, "koi": 1.2},
	"partly_cloudy": {"perch": 1.2, "bass": 1.1},
	"overcast":      {"bass": 1.4, "perch": 1.3, "carp": 1.2},
	"rain":          {"trout": 1.6, "catfish": 1.6, "salmon": 1.4, "minnow": 0.8},
	"storm":         {"sturgeon": 2.2, "catfish": 1.9, "salmon": 1.5, "minnow": 0.6, "koi": 0.7},
	"fog":           {"moonfish": 1.8, "carp": 1.4, "sturgeon": 1.3},
	"windy":         {"bass": 1.3, "perch": 1.2},
	"rainbow":       {"sunscale": 3.0, "koi": 1.8, "salmon": 1.3},
}
const BUG_MULT := {
	"clear":         {"butterfly": 1.4, "dragonfly": 1.3, "starwing": 1.2},
	"partly_cloudy": {"ladybug": 1.2},
	"overcast":      {"moth": 1.3, "beetle": 1.2},
	"rain":          {"beetle": 1.7, "jewel_beetle": 1.4, "butterfly": 0.3, "dragonfly": 0.6, "firefly": 0.4},
	"storm":         {"beetle": 1.3, "jewel_beetle": 1.5, "butterfly": 0.15, "dragonfly": 0.3, "ladybug": 0.4, "firefly": 0.2, "moth": 0.5},
	"fog":           {"moth": 1.8, "firefly": 1.4, "dragonfly": 0.7},
	"windy":         {"butterfly": 0.6, "dragonfly": 0.7, "beetle": 1.2},
	"rainbow":       {"starwing": 3.0, "butterfly": 2.0, "jewel_beetle": 1.5, "dragonfly": 1.4},
}
## Overall spawn-rate multipliers (bugs in the air, rare bubbling pools, fish bite speed).
const SPAWN_MULT := {
	"bugs":       {"rain": 0.65, "storm": 0.35, "windy": 0.8, "rainbow": 1.3},
	"rare_pools": {"rain": 1.5, "storm": 2.0, "fog": 1.3, "rainbow": 2.5},
	"fish_bite":  {"rain": 1.25, "storm": 1.35, "overcast": 1.1, "fog": 1.1},
}

static func fish_mult(state: String, fish_id: String) -> float:
	return float(FISH_MULT.get(state, {}).get(fish_id, 1.0))

static func bug_mult(state: String, bug_id: String) -> float:
	return float(BUG_MULT.get(state, {}).get(bug_id, 1.0))

static func spawn_mult(state: String, kind: String) -> float:
	return float(SPAWN_MULT.get(kind, {}).get(state, 1.0))

# ------------------------------------------------------------------------ forecast generation
## Day types and their weights (day 1 is always "fair" so new players see the valley at its best).
const DAY_TYPES := {"fair": 30, "fair_fog": 14, "cloudy": 12, "showers": 17, "storm": 8, "windy": 11, "rainy_night": 8}

## Deterministic schedule for a day: Array of [minute_of_day: int, state: String], sorted, first at 0.
## prev_state is how the previous day ended (continues past midnight).
static func generate_day(seed: int, day: int, prev_state: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, day, "hv_weather"])
	var start := prev_state
	if start == "rainbow" or start == "windy":
		start = "partly_cloudy"
	elif start == "fog":
		start = "clear"
	elif start == "storm":
		start = "rain"
	var out: Array = [[0, start]]
	var kind := "fair" if day <= 1 else _pick(rng, DAY_TYPES)
	var j := func(base_h: float, spread_h: float) -> int:
		return clampi(int((base_h + rng.randf_range(-spread_h, spread_h)) * 60.0), 0, 1439)
	if start == "rain":
		out.append([j.call(2.0, 1.0), "overcast"])
	match kind:
		"fair":
			out.append([j.call(4.5, 0.5), "clear"])
			out.append([j.call(12.5, 1.5), "partly_cloudy"])
			out.append([j.call(17.5, 1.0), "clear"])
		"fair_fog":
			out.append([j.call(4.0, 0.4), "fog"])
			out.append([j.call(8.6, 0.6), "partly_cloudy"])
			out.append([j.call(11.5, 1.0), "clear"])
			out.append([j.call(18.5, 1.0), "partly_cloudy"])
		"cloudy":
			out.append([j.call(4.5, 0.5), "partly_cloudy"])
			out.append([j.call(10.0, 1.5), "overcast"])
			out.append([j.call(16.0, 1.0), "partly_cloudy"])
			out.append([j.call(21.0, 1.0), "clear"])
		"showers":
			var rain_at: int = j.call(rng.randf_range(9.0, 14.5), 0.2)
			var rain_len := rng.randi_range(80, 200)
			out.append([j.call(4.5, 0.5), "partly_cloudy"])
			out.append([maxi(rain_at - 70, 330), "overcast"])
			out.append([rain_at, "rain"])
			_after_rain(rng, out, rain_at + rain_len)
		"storm":
			var st: int = j.call(rng.randf_range(11.0, 16.0), 0.2)
			out.append([j.call(4.5, 0.5), "partly_cloudy"])
			out.append([st - 90, "overcast"])
			out.append([st - 25, "rain"])
			out.append([st, "storm"])
			var st_end: int = st + rng.randi_range(90, 150)
			out.append([st_end, "rain"])
			_after_rain(rng, out, st_end + rng.randi_range(40, 70))
		"windy":
			out.append([j.call(4.5, 0.5), "partly_cloudy"])
			out.append([j.call(9.0, 1.0), "windy"])
			out.append([j.call(17.0, 1.0), "partly_cloudy"])
			out.append([j.call(21.0, 1.0), "clear"])
		"rainy_night":
			out.append([j.call(4.5, 0.5), "clear"])
			out.append([j.call(14.0, 1.0), "partly_cloudy"])
			out.append([j.call(18.5, 0.5), "overcast"])
			out.append([j.call(20.5, 0.4), "rain"])
	# sort, drop out-of-order / duplicate minutes
	out.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	var clean: Array = []
	for seg in out:
		var m := clampi(int(seg[0]), 0, 1439)
		if clean.size() > 0 and m <= int(clean[-1][0]):
			continue
		clean.append([m, String(seg[1])])
	return clean

static func _after_rain(rng: RandomNumberGenerator, out: Array, end_m: int) -> void:
	end_m = mini(end_m, 1380)
	var h := end_m / 60.0
	if h >= 7.0 and h <= 18.3:
		out.append([end_m, "rainbow"])
		out.append([end_m + rng.randi_range(55, 80), "partly_cloudy"])
		out.append([mini(end_m + rng.randi_range(200, 300), 1420), "clear"])
	else:
		out.append([end_m, "partly_cloudy"])
		out.append([mini(end_m + 150, 1420), "clear"])

static func _pick(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var total := 0
	for k in weights:
		total += int(weights[k])
	var r := rng.randi_range(0, total - 1)
	for k in weights:
		r -= int(weights[k])
		if r < 0:
			return k
	return weights.keys()[0]

## State active at minute m in a schedule.
static func state_at(schedule: Array, m: int) -> String:
	var s := "clear"
	for seg in schedule:
		if int(seg[0]) <= m:
			s = String(seg[1])
		else:
			break
	return s

## "Main" weather of a day for forecast boards: the most dramatic daytime state.
static func headline(schedule: Array) -> String:
	var rank := {"storm": 7, "rain": 6, "rainbow": 5, "fog": 4, "windy": 3, "overcast": 2, "partly_cloudy": 1, "clear": 0}
	var best := "clear"
	for seg in schedule:
		var m := int(seg[0])
		if m < 300 or m > 1290:
			continue
		if rank.get(String(seg[1]), 0) > rank.get(best, 0):
			best = String(seg[1])
	if best == "rainbow":
		best = "rain"
	return best
