class_name FishingData
extends RefCounted
## Fish species table + weighted roll by location / time of day / Fishing level.

## where: "lake" | "river" | "any";  time: "day" | "night" | "any"
## difficulty 0..1 drives how erratically the fish moves in the reel minigame.
const FISH := [
	{"id": "minnow", "where": "any", "time": "any", "level": 1, "weight": 40.0, "difficulty": 0.12, "xp": 10, "color": Color("b9c7cf")},
	{"id": "trout", "where": "river", "time": "any", "level": 1, "weight": 34.0, "difficulty": 0.32, "xp": 18, "color": Color("9fae7a")},
	{"id": "trout", "where": "lake", "time": "day", "level": 1, "weight": 12.0, "difficulty": 0.32, "xp": 18, "color": Color("9fae7a")},
	{"id": "carp", "where": "lake", "time": "any", "level": 2, "weight": 24.0, "difficulty": 0.4, "xp": 22, "color": Color("c8a45a")},
	{"id": "bass", "where": "lake", "time": "day", "level": 3, "weight": 18.0, "difficulty": 0.52, "xp": 28, "color": Color("6f8f4e")},
	{"id": "bass", "where": "river", "time": "day", "level": 3, "weight": 8.0, "difficulty": 0.52, "xp": 28, "color": Color("6f8f4e")},
	{"id": "salmon", "where": "river", "time": "any", "level": 5, "weight": 10.0, "difficulty": 0.68, "xp": 46, "color": Color("e58a6a")},
	{"id": "koi", "where": "lake", "time": "night", "level": 7, "weight": 4.0, "difficulty": 0.85, "xp": 95, "color": Color("f08a3c")},
]
const RARITY_STARS := {"common": 1, "uncommon": 2, "rare": 3, "epic": 4}
const RARITY_COLORS := {"common": Color("8fbf6a"), "uncommon": Color("5fa8d8"), "rare": Color("b07ad8"), "epic": Color("f2b33d")}

static func entry(id: String) -> Dictionary:
	for f in FISH:
		if f.id == id:
			return f
	return FISH[0]

static func candidates(where: String, night: bool, level: int) -> Array:
	var out := []
	for f in FISH:
		if f.where != "any" and f.where != where: continue
		if f.time == "day" and night: continue
		if f.time == "night" and not night: continue
		if level < f.level: continue
		out.append(f)
	return out

static func roll(where: String, night: bool, level: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var c := candidates(where, night, level)
	if c.is_empty():
		return FISH[0]
	var total := 0.0
	var weights := []
	for f in c:
		# higher levels tilt the odds toward rarer fish
		var w: float = f.weight * (1.0 + (level - 1) * 0.06 * f.difficulty * 2.0)
		if f.id == "salmon" and _is_dawn_dusk(): w *= 1.8
		weights.append(w)
		total += w
	var r := rng.randf() * total
	for i in c.size():
		r -= weights[i]
		if r <= 0.0:
			return c[i]
	return c[c.size() - 1]

static func _is_dawn_dusk() -> bool:
	var h := GameState.hour_float()
	return (h >= 5.0 and h < 8.0) or (h >= 18.0 and h < 21.0)
