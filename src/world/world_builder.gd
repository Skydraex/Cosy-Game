class_name WorldBuilder
extends Node3D
## World entry point (child "World" of WorldRoot, group "world").
## Builds terrain, water, sky/lighting, scenery, village, foliage and ambient FX in code.
## Public API (see SPEC.md): height_at, is_water, get_spawn_points, is_night.

var gen: TerrainGen
var sky: SkyCycle
var spawns: WorldSpawns
var _built := false

func _ready() -> void:
	name = "World"
	add_to_group("world")
	_ensure_built()

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	var t0 := Time.get_ticks_msec()
	gen = TerrainGen.new()
	gen.generate()
	var t1 := Time.get_ticks_msec()
	spawns = WorldSpawns.new(gen)
	spawns.generate()
	var t2 := Time.get_ticks_msec()

	var terrain := TerrainChunks.new()
	add_child(terrain)
	terrain.build(gen)
	var t3 := Time.get_ticks_msec()

	sky = SkyCycle.new()
	add_child(sky)

	var water := WorldWater.new()
	add_child(water)
	water.build(gen)

	var scenery := WorldScenery.new()
	add_child(scenery)
	scenery.build(gen, spawns, sky)
	var t4 := Time.get_ticks_msec()

	var fx := WorldFx.new()
	add_child(fx)
	fx.setup(gen, sky)

	_build_edge_walls()
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--world-timing"):
		print("[world] terrain %d ms, spawns %d ms, mesh %d ms, scenery %d ms" % [t1 - t0, t2 - t1, t3 - t2, t4 - t3])

# ------------------------------------------------------------------------------------------ API
## Exact terrain surface height at world (x, z).
func height_at(x: float, z: float) -> float:
	_ensure_built()
	return gen.height_at(x, z)

## True where the lake/river covers the ground.
func is_water(x: float, z: float) -> bool:
	_ensure_built()
	return gen.is_water(x, z)

## Deterministic spawn points for gatherables. kind: tree, rock, ore_copper, ore_iron, ore_gold,
## ore_crystal, berry_bush, mushroom, flower, herb, fiber, fish_spot, bug.
func get_spawn_points(kind: String) -> Array[Vector3]:
	_ensure_built()
	return spawns.get_points(kind)

func is_night() -> bool:
	_ensure_built()
	return sky.is_night()

## 0 (day) .. 1 (night), smooth. Handy for lights/FX elsewhere.
func night_factor() -> float:
	return sky.night_factor if sky else 0.0

## Terrain normal at (x, z).
func normal_at(x: float, z: float) -> Vector3:
	_ensure_built()
	return gen.normal_at(x, z)

# ------------------------------------------------------------------------------------------ edges
func _build_edge_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "EdgeWalls"
	add_child(body)
	var lim := 194.0
	for i in 4:
		var shape := BoxShape3D.new()
		var cs := CollisionShape3D.new()
		var horizontal := i < 2
		shape.size = Vector3(lim * 2.0 + 20.0, 400.0, 4.0) if horizontal else Vector3(4.0, 400.0, lim * 2.0 + 20.0)
		cs.shape = shape
		var sgn := -1.0 if i % 2 == 0 else 1.0
		cs.position = Vector3(0, 100, sgn * (lim + 2.0)) if horizontal else Vector3(sgn * (lim + 2.0), 100, 0)
		body.add_child(cs)
