class_name WorldSpawns
extends RefCounted
## Deterministic gatherable spawn points (seeded by Layout.SEED) placed in sensible biomes.
## Land points sit exactly on the terrain surface; fish spots sit on the water surface.
## Also keeps a spatial hash of everything handed out so decorative scenery can avoid it.

const KINDS := ["tree_birch", "tree_oak", "tree_maple", "tree_elder", "tree_starwood",
	"rock_stone", "rock_copper", "rock_iron", "rock_gold", "rock_crystal", "rock_starstone",
	"berry_bush", "mushroom", "flower", "herb", "fiber", "fish_spot", "bug", "moonpetal"]

## Legacy kinds (v1 spec) map onto the tier-1/equivalent v2 kinds.
const ALIASES := {"tree": "tree_birch", "rock": "rock_stone", "ore_copper": "rock_copper", "ore_iron": "rock_iron",
	"ore_gold": "rock_gold", "ore_crystal": "rock_crystal"}

## Magical starwood glade: a clearing deep in the forest (no decorative trees inside).
const GLADE_CENTER := Vector3(-217.0, 0, -249.0)
const GLADE_RADIUS := 14.0

## Clearance radius (m) each kind keeps from other spawns and from decorative scenery.
const CLEAR := {"tree_birch": 3.2, "tree_oak": 3.4, "tree_maple": 3.4, "tree_elder": 3.8, "tree_starwood": 3.6,
	"rock_stone": 2.2, "rock_copper": 2.2, "rock_iron": 2.2, "rock_gold": 2.2, "rock_crystal": 2.2, "rock_starstone": 2.4,
	"berry_bush": 1.8, "mushroom": 1.2, "flower": 1.2, "herb": 1.2, "fiber": 1.2, "fish_spot": 3.0, "bug": 1.5, "moonpetal": 1.2}

const HASH_CELL := 8.0

## Which map this valley is. Map 1 = Hearthvale valley; maps 2/3 (later) get more of the top tiers.
var map_id := 1
var use_v33 := true             # false = the old zone placement (A/B review only)
var placement: WorldPlacement
## Nodes per tier per map, sprinkled valley-wide (plus the quarry/forest/glade extras in generate()).
const TIER_COUNTS := {
	1: {"tree_birch": 22, "tree_oak": 14, "tree_maple": 8, "tree_elder": 4, "tree_starwood": 2,
		"rock_stone": 12, "rock_copper": 10, "rock_iron": 7, "rock_gold": 4, "rock_crystal": 3, "rock_starstone": 2},
	2: {"tree_birch": 12, "tree_oak": 14, "tree_maple": 14, "tree_elder": 10, "tree_starwood": 5,
		"rock_stone": 8, "rock_copper": 10, "rock_iron": 12, "rock_gold": 9, "rock_crystal": 6, "rock_starstone": 4},
	3: {"tree_birch": 8, "tree_oak": 8, "tree_maple": 12, "tree_elder": 14, "tree_starwood": 10,
		"rock_stone": 6, "rock_copper": 6, "rock_iron": 10, "rock_gold": 12, "rock_crystal": 10, "rock_starstone": 9},
}
## Valley regions in different biomes: [centre, radius].
const SPRINKLE_REGIONS := [
	[Vector3(-161.5, 0, -199.5), 82.5], [Vector3(201.7, 0, 182.5), 67.5], [Vector3(-238.1, 0, 228.2), 75.0], [Vector3(212.5, 0, -183.5), 75.0],
	[Vector3(38.4, 0, -268.9), 52.5], [Vector3(-291.9, 0, -19.5), 45.0], [Vector3(0.0, 0, 209.5), 52.5], [Vector3(268.4, 0, 19.2), 45.0],
	[Vector3(-98.0, 0, 98.0), 45.0], [Vector3(98.0, 0, -98.0), 45.0], [Vector3(-51.0, 0, -51.0), 37.5], [Vector3(90.5, 0, 60.3), 37.5],
]
var gen: TerrainGen
var points := {}                 # kind -> Array[Vector3]
var _hash := {}                  # Vector2i -> Array of Vector4(x, y, z, radius)
var _rng := RandomNumberGenerator.new()

func _init(g: TerrainGen) -> void:
	gen = g

func get_points(kind: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	kind = ALIASES.get(kind, kind)
	if points.has(kind):
		out.assign(points[kind])
	else:
		push_warning("World.get_spawn_points: unknown kind '%s'" % kind)
	return out

func generate() -> void:
	_rng.seed = Layout.SEED
	for k in KINDS:
		points[k] = []
	# SPEC v33 (owner): map 1 has no resource zones; World's exploration placement spreads every kind over the map
	if map_id == 1 and use_v33:
		placement = WorldPlacement.new(self)
		placement.run()
		return
	var Q: Dictionary = Layout.QUARRY
	var F: Dictionary = Layout.FOREST
	var M: Dictionary = Layout.MEADOW
	var L: Dictionary = Layout.LAKE
	# v20 (P43): tiers are spread over the whole valley, rarer the higher they go. Low tiers common everywhere,
	# high tiers a light sprinkle in varied biomes. Per-map counts live in TIER_COUNTS (maps 2/3 carry the top tiers later).
	var tc: Dictionary = TIER_COUNTS[map_id]
	# quarry keeps the densest stone/copper and a few of each ore, as the "mining place"
	_scatter("rock_stone", 10, Q.center, Q.radius * 0.3, Q.radius * 0.7, 0.88)
	_scatter("rock_copper", 8, Q.center, Q.radius * 0.2, Q.radius * 0.66, 0.9)
	_scatter("rock_iron", 3, Q.center, 0.0, Q.radius * 0.56, 0.92)
	for kind in ["rock_starstone", "rock_crystal", "rock_gold", "rock_iron", "rock_copper", "rock_stone"]:
		_sprinkle(kind, int(tc.get(kind, 0)), 0.9)
	# trees: starwood keeps two in the hidden glade (lore), the rest of every species is sprinkled across the valley
	_scatter("tree_starwood", 2, GLADE_CENTER, 4.0, GLADE_RADIUS * 0.8, 0.84)
	for kind in ["tree_starwood", "tree_elder", "tree_maple", "tree_oak", "tree_birch"]:
		_sprinkle(kind, int(tc.get(kind, 0)), 0.85)
	# the forest stays leafy with low tiers
	_scatter("tree_birch", 8, F.center, F.radius * 0.5, F.radius * 1.3, 0.85)
	_scatter("tree_oak", 8, F.center, F.radius * 0.3, F.radius * 1.05, 0.84)
	# forage
	_scatter("mushroom", 14, F.center, 0.0, F.radius * 0.9, 0.84)
	_scatter("berry_bush", 8, F.center, F.radius * 0.55, F.radius * 1.15, 0.86)
	_scatter("berry_bush", 6, M.center, M.radius * 0.3, M.radius * 1.05, 0.88)
	_scatter("herb", 6, F.center, F.radius * 0.6, F.radius * 1.2, 0.86)
	_scatter("herb", 6, M.center, M.radius * 0.5, M.radius * 1.1, 0.88)
	_scatter("flower", 14, M.center, 0.0, M.radius * 0.95, 0.88)
	_scatter("flower", 4, L.center, L.radius * 1.1, L.radius * 1.6, 0.88)
	_scatter("fiber", 10, M.center, 0.0, M.radius * 1.1, 0.88)
	_scatter("fiber", 6, Vector3(-40, 0, 35), 0.0, 45.0, 0.9)
	# bugs
	_scatter("bug", 8, M.center, 0.0, M.radius * 0.95, 0.85)
	_scatter("bug", 3, L.center, L.radius * 1.05, L.radius * 1.45, 0.85)
	_scatter("bug", 3, F.center, F.radius * 0.4, F.radius * 1.0, 0.84)
	# fishing
	_scatter("moonpetal", 6, GLADE_CENTER, 2.0, GLADE_RADIUS - 1.0, 0.84)
	_fish_lake(10)
	_fish_river(6)
	_fish_extra()

# ------------------------------------------------------------------------------------------ helpers
## Spread `count` nodes over the valley, one region at a time in turn, so no tier clumps in one place.
func _sprinkle(kind: String, count: int, min_normal_y: float) -> void:
	if count <= 0:
		return
	var start := _rng.randi() % SPRINKLE_REGIONS.size()
	for k in count:
		var reg: Array = SPRINKLE_REGIONS[(start + k * 3) % SPRINKLE_REGIONS.size()]
		_scatter(kind, 1, reg[0], 0.0, reg[1], min_normal_y)

func _scatter(kind: String, count: int, center: Vector3, rmin: float, rmax: float, min_normal_y: float) -> void:
	var placed := 0
	var tries := 0
	var arr: Array = points[kind]
	var clear: float = CLEAR[kind]
	while placed < count and tries < count * 400:
		tries += 1
		var a := _rng.randf() * TAU
		var r := sqrt(lerpf(rmin * rmin / maxf(rmax * rmax, 0.01), 1.0, _rng.randf())) * rmax
		var x := center.x + cos(a) * r
		var z := center.z + sin(a) * r
		var is_rock := rock_rules and kind.begins_with("rock_")
		if not land_ok(x, z, minf(min_normal_y, ROCK_MIN_NORMAL) if is_rock else min_normal_y):
			continue
		if is_rock and not rock_ok(x, z, kind):
			continue
		if is_occupied(x, z, clear):
			continue
		var p := Vector3(x, gen.height_at(x, z), z)
		arr.append(p)
		occupy(x, p.y, z, clear)
		placed += 1
	if placed < count and rock_rules and kind.begins_with("rock_"):
		placed += _scatter_rock_anywhere(kind, count - placed)
	if placed < count:
		push_warning("WorldSpawns: only placed %d/%d %s" % [placed, count, kind])

# ------------------------------------------------------------------------------------------ P65 / SPEC v33 rock rules
## Applied to the current map now (owner P65); World's v33 layout replaces the zone code after approval.
## Rock and ore only where rock belongs: at the foot of / along cliff faces (climbable rock), on rocky ground
## (terrain rock mask), on river and lake banks, and around the waterfall. Never in open meadow.
## Better ore (gold and up) only at cliffs, rocky ground or the waterfall: never on plain banks.
var rock_rules := true               # false = the old zone/region placement (before/after review images)
const ROCK_MIN_NORMAL := 0.8         # cliff feet are a little sloped
const ROCK_CLIFF_RING := [3.0, 6.0, 10.0, 14.0]
const ROCK_SAME_KIND_GAP := 30.0     # the anywhere-fallback keeps nodes of one kind this far apart (no hotspots)

func rock_ok(x: float, z: float, kind: String) -> bool:
	var high := kind in ["rock_gold", "rock_crystal", "rock_starstone"]
	if Vector2(x - WorldFeatures.FALLS.x, z - WorldFeatures.FALLS.z).length() < 35.0:
		return true
	if gen.mask_at(x, z).a > 0.4:
		return true
	for r in ROCK_CLIFF_RING:
		for i in 8:
			var a := i * TAU / 8.0
			var sx := x + cos(a) * float(r)
			var sz := z + sin(a) * float(r)
			if gen.climbable_at(sx, sz) or (float(r) <= 6.0 and gen.mask_at(sx, sz).a > 0.5):
				return true
	if high:
		return false
	var wsd := gen.water_sd_at(x, z)
	return wsd >= 2.5 and wsd <= 7.0          # river / lake / pond bank

## A region had no rocky ground: place the rest anywhere on the map where rock belongs, spread out.
func _scatter_rock_anywhere(kind: String, count: int) -> int:
	var arr: Array = points[kind]
	var clear: float = CLEAR[kind]
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 3000:
		tries += 1
		var x := _rng.randf_range(-380.0, 380.0)
		var z := _rng.randf_range(-380.0, 380.0)
		if not land_ok(x, z, ROCK_MIN_NORMAL) or not rock_ok(x, z, kind) or is_occupied(x, z, clear):
			continue
		var crowded := false
		for q in arr:
			if Vector2(q.x - x, q.z - z).length() < ROCK_SAME_KIND_GAP:
				crowded = true
				break
		if crowded:
			continue
		var p := Vector3(x, gen.height_at(x, z), z)
		arr.append(p)
		occupy(x, p.y, z, clear)
		placed += 1
	return placed

## Land suitable for a gatherable or decoration: inside the valley, dry, not steep,
## not in the village / plots / on a path.
func land_ok(x: float, z: float, min_normal_y: float = 0.85) -> bool:
	if absf(x) > 388.0 or absf(z) > 388.0:
		return false
	if Vector2(x - Layout.VILLAGE.x, z - Layout.VILLAGE.z).length() < TerrainGen.VILLAGE_FLAT + 6.0:
		return false
	var half := Layout.PLOT_SIZE * 0.5 + 6.0
	for c in Layout.PLOTS:
		if absf(x - c.x) < half and absf(z - c.z) < half:
			return false
	if gen.path_dist_at(x, z) < 4.0:
		return false
	if gen.in_lane_slot(x, z, 3.0):
		return false
	if WorldFeatures.blocks_spawns(x, z):
		return false
	if gen.water_sd_at(x, z) < 2.5:
		return false
	if gen.height_at(x, z) < Layout.WATER_Y + 0.5:
		return false
	if gen.normal_at(x, z).y < min_normal_y:
		return false
	return true

func _fish_lake(count: int) -> void:
	var L: Dictionary = Layout.LAKE
	var arr: Array = points["fish_spot"]
	var placed := 0
	var tries := 0
	while placed < count and tries < 4000:
		tries += 1
		var a := _rng.randf() * TAU
		var r: float = _rng.randf_range(0.45, 1.1) * L.radius
		var x: float = L.center.x + cos(a) * r
		var z: float = L.center.z + sin(a) * r
		if _fish_ok(x, z):
			arr.append(Vector3(x, Layout.WATER_Y, z))
			occupy(x, Layout.WATER_Y, z, 6.0)
			placed += 1

func _fish_river(count: int) -> void:
	var poly := gen.river_polyline
	var arr: Array = points["fish_spot"]
	var placed := 0
	var tries := 0
	while placed < count and tries < 4000:
		tries += 1
		var j := _rng.randi_range(2, poly.size() - 3)
		var a := poly[j]
		var b := poly[j + 1]
		var t := _rng.randf()
		var p := a.lerp(b, t)
		var nrm := (b - a).normalized().orthogonal()
		p += nrm * _rng.randf_range(-3.0, 3.0)
		if absf(p.x) > 380.0 or absf(p.y) > 380.0:
			continue
		if Vector2(p.x - Layout.LAKE.center.x, p.y - Layout.LAKE.center.z).length() < Layout.LAKE.radius * 1.5:
			continue
		if _fish_ok(p.x, p.y):
			arr.append(Vector3(p.x, Layout.WATER_Y, p.y))
			occupy(p.x, Layout.WATER_Y, p.y, 6.0)
			placed += 1

## A couple of spots in each pond and one in the waterfall pool.
func _fish_extra() -> void:
	var arr: Array = points["fish_spot"]
	for pd in WorldFeatures.all_ponds():
		var c: Vector2 = pd[0]
		var placed := 0
		for k in 40:
			if placed >= 2:
				break
			var a := _rng.randf() * TAU
			var r: float = _rng.randf_range(0.0, 0.6) * pd[1]
			var x := c.x + cos(a) * r
			var z := c.y + sin(a) * r
			if gen.height_at(x, z) < Layout.WATER_Y - 0.4 and not is_occupied(x, z, 3.0):
				arr.append(Vector3(x, Layout.WATER_Y, z))
				occupy(x, Layout.WATER_Y, z, 3.0)
				placed += 1
	var fx := WorldFeatures.FALLS_POOL.x
	var fz := WorldFeatures.FALLS_POOL.z + 1.5
	if gen.height_at(fx, fz) < Layout.WATER_Y - 0.4:
		arr.append(Vector3(fx, Layout.WATER_Y, fz))
		occupy(fx, Layout.WATER_Y, fz, 3.0)

## Water at least 0.6 m deep, 2–8 m from the shore (castable from land), spaced apart.
func _fish_ok(x: float, z: float) -> bool:
	var sd := gen.water_sd_at(x, z)
	if sd > -2.0 or sd < -8.0:
		return false
	if gen.height_at(x, z) > Layout.WATER_Y - 0.6:
		return false
	return not is_occupied(x, z, 6.0)

func _key(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / HASH_CELL), floori(z / HASH_CELL))

func occupy(x: float, y: float, z: float, r: float) -> void:
	var k := _key(x, z)
	if not _hash.has(k):
		_hash[k] = []
	_hash[k].append(Vector4(x, y, z, r))

## True if a circle (x, z, r) overlaps anything registered.
func is_occupied(x: float, z: float, r: float) -> bool:
	var k := _key(x, z)
	var span := int(ceil((r + 6.0) / HASH_CELL))
	for dz in range(-span, span + 1):
		for dx in range(-span, span + 1):
			var kk := Vector2i(k.x + dx, k.y + dz)
			if not _hash.has(kk):
				continue
			for v in _hash[kk]:
				var e: Vector4 = v
				var rr := e.w + r
				if (e.x - x) * (e.x - x) + (e.z - z) * (e.z - z) < rr * rr:
					return true
	return false
