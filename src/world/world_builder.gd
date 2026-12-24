class_name WorldBuilder
extends Node3D
## World entry point (child "World" of WorldRoot, group "world").
## Builds terrain, water, sky/lighting, scenery, village, foliage and ambient FX in code.
## Public API (see SPEC.md): height_at, is_water, get_spawn_points, is_night.

var gen: TerrainGen
var sky: SkyCycle
var spawns: WorldSpawns
var terrain: TerrainChunks
var scenery: WorldScenery
var nav: NavigationRegion3D
var _markers := {}
var _yaws := {}

## Local player walked into a secret area (once per session per secret).
signal secret_found(secret_id: String)
## NPC navmesh finished baking.
signal nav_baked
var _player_light: OmniLight3D
## True once the NPC navigation mesh has finished baking (NavigationRegion3D "Navigation").
var nav_ready := false
var _built := false

func _ready() -> void:
	name = "World"
	add_to_group("world")
	_ensure_built()

## Perf P32: set true before add_child (WorldRoot does) to spread the build over frames behind the loading screen.
## Terrain data, spawns and the public API are ready at once either way; meshes, water, scenery, village and nav follow
## one stage per frame, then `built` fires and `is_built` is true. Tests and tools keep the old one-frame build.
var async_build := false
var is_built := false
signal built
signal build_progress(fraction: float, stage: String)

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	gen = TerrainGen.new()
	preload("res://src/perf/terrain_cache.gd").generate(gen)      # Perf: cached terrain arrays (MD5 of src/world/*.gd), ~19 s -> 75 ms
	var tm := TerrainGen.BootTimer.new()
	spawns = WorldSpawns.new(gen)
	spawns.generate()
	tm.lap("spawns")
	if async_build and is_inside_tree():
		_build_rest_async.call_deferred()
		return
	for st in STAGES:
		call(st)
		tm.lap(st)
	_finish_build()
	tm.lap("perf.tune")

const STAGES := ["_stage_terrain", "_stage_water", "_stage_scenery", "_stage_fx", "_stage_nav"]

func _build_rest_async() -> void:
	for k in STAGES.size():
		build_progress.emit(float(k) / STAGES.size(), STAGES[k])
		await get_tree().process_frame
		call(STAGES[k])
	await get_tree().process_frame
	_finish_build()

func _stage_terrain() -> void:
	terrain = TerrainChunks.new()
	add_child(terrain)
	terrain.build(gen)
	sky = SkyCycle.new()
	add_child(sky)

func _stage_water() -> void:
	water = WorldWater.new()
	add_child(water)
	water.build(gen)

func _stage_scenery() -> void:
	scenery = WorldScenery.new()
	add_child(scenery)
	scenery.build(gen, spawns, sky)

func _stage_fx() -> void:
	var fx := WorldFx.new()
	add_child(fx)
	fx.setup(gen, sky)
	_build_edge_walls()
	_build_grade()
	_build_markers()
	_build_player_light()

func _stage_nav() -> void:
	_build_navigation()

func _finish_build() -> void:
	var perf: Node = preload("res://src/perf/world_perf.gd").new()      # Performance v0.2.1 (src/perf/): walk-in building HLOD proxies, prop distance fade
	perf.name = "WorldPerf"
	add_child(perf)
	perf.tune(self)
	is_built = true
	build_progress.emit(1.0, "done")
	built.emit()
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--world-timing"):
		print("[world] static mem %d MB" % (OS.get_static_memory_usage() / 1048576))
		var counts := {}
		for mmi in find_children("*", "MultiMeshInstance3D", true, false):
			counts["mm_instances"] = counts.get("mm_instances", 0) + (mmi as MultiMeshInstance3D).multimesh.instance_count
			counts["mm_nodes"] = counts.get("mm_nodes", 0) + 1
		print("[world] ", counts, " nodes=", get_child_count())

# ------------------------------------------------------------------------------------------ API
## Exact terrain surface height at world (x, z).
func height_at(x: float, z: float) -> float:
	if Layout.in_home_space(x, z): return 0.0     # home-plot instances (v12) are flat and outside the terrain
	_ensure_built()
	return gen.height_at(x, z)

## True where the lake/river covers the ground.
func is_water(x: float, z: float) -> bool:
	if Layout.in_home_space(x, z): return false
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
	if Layout.in_home_space(x, z): return Vector3.UP
	_ensure_built()
	return gen.normal_at(x, z)

## Named place (see team/MARKERS.md). Returns Vector3.ZERO (and warns) for unknown names.
func get_marker(marker_name: String) -> Vector3:
	_ensure_built()
	if _markers.has(marker_name):
		return _markers[marker_name]
	push_warning("World.get_marker: unknown marker '%s'" % marker_name)
	return Vector3.ZERO

## All named places: {name: Vector3}.
func markers() -> Dictionary:
	_ensure_built()
	return _markers.duplicate()

## Weather hook (Weather team). Keys, all 0..1 unless noted:
##   cloudiness, wetness, fog, wind, rain, storm, lightning (flash strength; decays by itself).
func set_weather(params: Dictionary) -> void:
	_ensure_built()
	sky.set_weather(params)
	if params.has("wetness"):
		terrain.material.set_shader_parameter("wetness", clampf(float(params.wetness), 0.0, 1.0))
	if params.has("wind"):
		var wv := clampf(float(params.wind), 0.0, 1.0)
		scenery.set_wind(wv)

## Weather team's per-frame hook (their key names). See team/inbox/weather.md.
func apply_weather(p: Dictionary) -> void:
	var q := {}
	if p.has("cloud"): q["cloudiness"] = p.cloud
	if p.has("rain"): q["rain"] = p.rain
	if p.has("storm"): q["storm"] = p.storm
	if p.has("wet"): q["wetness"] = p.wet
	if p.has("fog"): q["fog"] = p.fog
	if p.has("wind"): q["wind"] = p.wind
	if p.has("flash"): q["lightning"] = p.flash
	set_weather(q)

## Which weather channels World applies itself (Weather skips its fallbacks for these).
func weather_features() -> PackedStringArray:
	return PackedStringArray(["sky", "light", "fog", "wetness", "wind", "flash"])

func is_nav_ready() -> bool:
	return nav_ready

func get_weather() -> Dictionary:
	return sky.weather.duplicate()

# ------------------------------------------------------------------------------------------ markers
func _m(n: String, x: float, z: float, lift := 0.0) -> void:
	var p := Vector3(x, gen.height_at(x, z), z)
	# QA S1: a ground marker must never sit in water (villagers walked into the lake to reach lake_shore_east)
	if gen.is_water(x, z) or p.y < Layout.WATER_Y + 0.2:
		p = nearest_land(p, 30.0)
	_markers[n] = p + Vector3(0, lift, 0)

## Villager -> home (Narrative's mapping). home_<id> = that building's door.
const HOMES := {"maple": "bakery", "pip": "bakery", "brann": "smithy", "marigold": "tavern_back_door", "fennick": "market",
	"barnaby": "lake_cottage", "posy": "home_1", "juniper": "home_2", "rowan": "home_3", "orrin": "library"}
## Villager -> workplace marker.
const WORK := {"maple": "bakery_counter", "brann": "smithy_anvil", "posy": "wardrobe", "fennick": "market_stall",
	"barnaby": "pier_end", "juniper": "herb_garden", "rowan": "carpenter_yard", "orrin": "observatory_deck",
	"pip": "playground", "marigold": "tavern_bar"}

func _build_markers() -> void:
	_m("well", 0, 2.6)
	_m("spawn", Layout.SPAWN.x, Layout.SPAWN.z)
	_m("market_stall", Layout.SHOP.x, Layout.SHOP.z + 2.0)
	_m("shop", Layout.SHOP.x, Layout.SHOP.z + 2.0)
	_m("wardrobe", Layout.WARDROBE.x - 1.5, Layout.WARDROBE.z)
	_m("workbench", Layout.WORKBENCH.x + 1.5, Layout.WORKBENCH.z)
	_m("cooking_station", Layout.COOKING.x + 1.5, Layout.COOKING.z)
	var nb_front := Layout.NOTICE_BOARD - Layout.NOTICE_BOARD.normalized() * 1.8     # in front of the board (it faces the fountain)
	_m("notice_board", nb_front.x, nb_front.z)
	var v := scenery.village
	for k in v.markers:
		_markers[k] = v.markers[k]
		_yaws[k] = v.yaws.get(k, 0.0)
	for k in scenery.extra_markers:
		var e: Vector3 = scenery.extra_markers[k]
		_m(k, e.x, e.z)
	for villager in HOMES:
		var door_name: String = HOMES[villager]
		if not door_name.ends_with("_door"):
			door_name += "_door"
		if _markers.has(door_name):
			_markers["home_" + villager] = _markers[door_name]
			var inside := door_name.replace("_door", "_inside")
			var ins: Vector3 = _markers.get(inside, _markers[door_name])
			_markers["inside_" + villager] = ins
			_markers["bed_" + villager] = ins
	for villager in WORK:
		if _markers.has(WORK[villager]):
			_markers["work_" + villager] = _markers[WORK[villager]]
	var bridge := scenery.get_node_or_null("Bridge") as Node3D
	if bridge:
		_markers["river_bridge"] = bridge.to_global(Vector3(0, 1.8, 7.0))
	_m("lake_shore_west", -214.0, 170.0)              # QA: clear of the fisher hut (its bench station sat inside the hut)
	_m("lake_shore_east", -181.1, 223.7)
	_m("lake_shore_south", -235.1, 295.7)
	var paths := TerrainGen.PATHS
	var fp: Array = paths["forest"]
	_m("forest_gate", fp[fp.size() - 2].x, fp[fp.size() - 2].y)
	var qp: Array = paths["quarry"]
	_m("quarry_entrance", qp[qp.size() - 2].x, qp[qp.size() - 2].y)
	_m("meadow_hill", 196.0, 176.0)                     # v33: a flower patch on the sunny south-east rise (name kept for events)
	_m("windmill_field", 52, -2)
	var pond_names := ["pond_forest", "pond_village", "pond_meadow", "pond_garden"]
	for i in WorldFeatures.PONDS.size():
		var pc: Vector2 = WorldFeatures.PONDS[i][0]
		var pr: float = WorldFeatures.PONDS[i][1]
		_m("pond_%d" % (i + 1), pc.x + pr + 2.0, pc.y)
		_markers[pond_names[i]] = _markers["pond_%d" % (i + 1)]
	for i in WorldFeatures.PONDS_V33.size():      # v33 ponds: pond_5 .. pond_9
		var qc: Vector2 = WorldFeatures.PONDS_V33[i][0]
		_m("pond_%d" % (WorldFeatures.PONDS.size() + i + 1), qc.x + float(WorldFeatures.PONDS_V33[i][1]) + 2.0, qc.y)
	_m("secret_tunnel_entrance", WorldFeatures.TUNNEL_B.x, WorldFeatures.TUNNEL_B.y)
	_markers["secret_hill_tunnel"] = _markers["secret_tunnel_entrance"]
	_m("secret_glade", WorldFeatures.GLADE.x + 3.0, WorldFeatures.GLADE.z)
	_markers["secret_hidden_glade"] = _markers["secret_glade"]
	_m("waterfall", WorldFeatures.FALLS_POOL.x + 6.0, WorldFeatures.FALLS_POOL.z + 9.0)
	_m("waterfall_pool", WorldFeatures.FALLS_POOL.x + 4.0, WorldFeatures.FALLS_POOL.z + 7.5)
	_m("secret_waterfall_cave", WorldFeatures.CAVE_B.x + 2.0, WorldFeatures.CAVE_B.y)
	_m("secret_sunken_garden", WorldFeatures.SUNKEN.x + 4.0, WorldFeatures.SUNKEN.z)
	_m("sunken_garden_stairs", WorldFeatures.STAIR_B.x, WorldFeatures.STAIR_B.y)
	for i in Layout.PLOTS.size():
		var c: Vector3 = Layout.PLOTS[i]
		_m("plot_%d_centre" % i, c.x, c.z)
	# event spots (Events team)
	_m("starfall_field", 176.2, 208.0)
	for k in WorldFeatures.CLEARINGS:
		var cc: Vector2 = WorldFeatures.CLEARINGS[k][0]
		_m(k, cc.x, cc.y)
	_markers["golden_shoal"] = Vector3(Layout.LAKE.center.x, Layout.WATER_Y, Layout.LAKE.center.z)
	_m("caravan_spot", 17, -17)
	_m("quarry_floor", 175.0, 112.0)                    # v33: no quarry; the boulder field east of the village (name kept)
	_m("pet_hide_1", WorldVillage.WINDMILL_POS.x + 4.0, WorldVillage.WINDMILL_POS.z - 3.0)
	_m("pet_hide_2", 44, 37)
	_m("pet_hide_3", WorldVillage.WELL_POS.x - 2.0, WorldVillage.WELL_POS.z + 2.0)
	if _markers.has("herb_garden"):
		var hg: Vector3 = _markers["herb_garden"]
		_m("pet_hide_4", hg.x + 2.5, hg.z + 2.5)
	if _markers.has("observatory_deck"):
		_markers["observatory"] = _markers["observatory_deck"]
	_m("cave_inside", WorldFeatures.CAVE_B.x, WorldFeatures.CAVE_B.y)
	_m("tunnel_inside", (WorldFeatures.TUNNEL_A.x + WorldFeatures.TUNNEL_B.x) * 0.5, (WorldFeatures.TUNNEL_A.y + WorldFeatures.TUNNEL_B.y) * 0.5)
	var fs: Vector3 = scenery.features.first_stump
	_m("first_tree_stump", fs.x + 2.2, fs.z)

## Nearest dry, walkable point to `pos` (for "unstuck" and for lifting a player out of deep water): searches outward in rings
## for ground above the water line that is not steep. Returns `pos` on the ground if it is already fine.
func nearest_land(pos: Vector3, max_radius := 60.0) -> Vector3:
	_ensure_built()
	var r := 0.0
	while r <= max_radius:
		var steps := maxi(1, int(TAU * r / 1.5))
		for i in steps:
			var a := TAU * i / steps
			var x := clampf(pos.x + cos(a) * r, -396.0, 396.0)
			var z := clampf(pos.z + sin(a) * r, -396.0, 396.0)
			var h := gen.height_at(x, z)
			if h > Layout.WATER_Y + 0.25 and gen.normal_at(x, z).y > 0.75:
				return Vector3(x, h, z)
		r += 1.0
	return Vector3(Layout.SPAWN.x, gen.height_at(Layout.SPAWN.x, Layout.SPAWN.z), Layout.SPAWN.z)

## Lake/river/pond surface height.
func water_level() -> float:
	return Layout.WATER_Y

# ---- Water volume API (Water specialist; details in src/world/world_water.gd, node group "water")
var water: WorldWater

## Height of the water surface at (x, z) (use this for swimming, not the constant).
func water_surface_at(x: float, z: float) -> float:
	_ensure_built()
	return water.surface_height_at(x, z)

## Metres of water over the bed at (x, z); 0 on dry land.
func depth_at(x: float, z: float) -> float:
	_ensure_built()
	if Layout.in_home_space(x, z): return 0.0
	return water.depth_at(x, z)

## True when pos is over water and at or below the surface.
func is_in_water(pos: Vector3) -> bool:
	_ensure_built()
	if Layout.in_home_space(pos.x, pos.z): return false
	return water.is_in_water(pos)

## True where the water is too deep to stand (default deeper than 0.9 m).
func is_deep_water(x: float, z: float, limit: float = WorldWater.WADE_DEPTH) -> bool:
	_ensure_built()
	if Layout.in_home_space(x, z): return false
	return water.is_deep(x, z, limit)

## Nearest place a character can stand (dry, gentle slope, a step back from the waterline). y = ground height.
## max_depth > 0 also accepts shallows up to that depth. ok: optional Callable(Vector3) -> bool to reject points.
func nearest_standable_shore_point(pos: Vector3, max_depth: float = 0.0, ok: Callable = Callable()) -> Vector3:
	_ensure_built()
	return water.nearest_standable_shore_point(pos, max_depth, 120.0, ok)

func nearest_shore_point(pos: Vector3) -> Vector3:
	return nearest_standable_shore_point(pos)

## Footstep surface: "stone" | "wood" | "dirt" | "sand" | "grass" (Audio team). Thresholds follow what the terrain
## shader actually paints (P39: no hard cobble/rock steps on grass beside a path or the plaza).
## y (optional): the foot height; deck/bridge wood only counts when standing above the ground there.
func surface_at(x: float, z: float, y: float = NAN) -> String:
	_ensure_built()
	var p := Vector2(x, z)
	if p.length() < WorldVillage.PLAZA_R + 0.2:          # shader: cobbles fade out across PLAZA_R +-1.2 m
		return "stone"
	var h := gen.height_at(x, z)
	var raised := is_nan(y) or y > h + 0.12
	if raised:
		for key in ["pier_start", "pier_end", "river_bridge"]:
			if _markers.has(key):
				var mv: Vector3 = _markers[key]
				if p.distance_to(Vector2(mv.x, mv.z)) < 5.5:
					return "wood"
	var m := gen.mask_at(x, z)
	if m.r > 0.5:                                       # shader: path = smoothstep(0.38, 0.62, mask.r + noise)
		return "dirt"
	if h < Layout.WATER_Y + 0.55 and gen.water_sd_at(x, z) < 8.0:   # shader: sand below water_y + 0.3..0.75
		return "sand"
	if gen.normal_at(x, z).y < 0.64:                    # shader: rock where slope > 0.36
		return "stone"
	if m.a > 0.55:                                      # quarry dust (gravelly ground)
		return "dirt"
	if WorldFeatures.in_hard_reserved(x, z):            # tunnel, cave mouth, stone stairs
		return "stone"
	return "grass"

## Facing (yaw, radians; 0 = looking along -Z) for seats/spots that have one, else 0.
func get_marker_yaw(marker_name: String) -> float:
	return _yaws.get(marker_name, 0.0)

## Fish tables per water body: "lake" | "river" | "pond" | "waterfall" | "" (not water).
func water_kind_at(x: float, z: float) -> String:
	if not is_water(x, z):
		return ""
	if Vector2(x - WorldFeatures.FALLS.x, z - WorldFeatures.FALLS.z).length() < 14.0:
		return "waterfall"
	if WorldFeatures.pond_sd(x, z, gen._n_shape) < 1.0:
		return "pond"
	if Vector2(x - Layout.LAKE.center.x, z - Layout.LAKE.center.z).length() < Layout.LAKE.radius * 1.3:
		return "lake"
	return "river"

# Main-quest hooks
func set_hearth_level(level: float) -> void:
	scenery.village.set_hearth_level(clampf(level, 0.0, 1.0))

# ------------------------------------------------------------------------------------------ restorations (SPEC v9.1)
## Restoration id -> marker it happens at, glow colour.
const RESTORATIONS := {
	"plaza_fountain": ["fountain", Color(0.7, 0.95, 1.0)], "murmur_bridge": ["river_bridge", Color(1.0, 0.8, 0.5)],
	"boathouse": ["pier_start", Color(0.6, 0.8, 1.0)], "observatory": ["observatory_deck", Color(0.8, 0.85, 1.0)],
	"hearth_crown": ["hearth_shrine", Color(1.0, 0.85, 0.45)]}
var _restored := {}
var _restoration_nodes := {}

## Client-side visuals for the LOCAL player's Hearthlight Ledger restorations (nothing is saved or replicated).
## v1 visuals: a soft coloured light and rising sparkles at the restored place; the hearth also burns at full height.
func set_restoration(id: String, on: bool) -> void:
	_ensure_built()
	_restored[id] = on
	if id == "hearth_crown" and on:
		set_hearth_level(1.0)
	# AD r99: the fountain always runs (a dry basin left the eight rim-jet nozzles reading as bare brown stakes);
	# restoring it adds the glow and sparkles below, it never switches the water off.
	if id == "plaza_fountain" and scenery.village.fountain_water:
		scenery.village.fountain_water.visible = true
	if not RESTORATIONS.has(id) or not _markers.has(RESTORATIONS[id][0]):
		return
	if not _restoration_nodes.has(id):
		if not on:
			return
		_restoration_nodes[id] = _restoration_glow(id)
	(_restoration_nodes[id] as Node3D).visible = on

func is_restored(id: String) -> bool:
	return bool(_restored.get(id, false))

func _restoration_glow(id: String) -> Node3D:
	var col: Color = RESTORATIONS[id][1]
	var holder := Node3D.new()
	holder.name = "Restoration_" + id
	holder.position = (_markers[RESTORATIONS[id][0]] as Vector3) + Vector3(0, 2.0, 0)
	add_child(holder)
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = 9.0
	l.light_energy = 1.1
	l.shadow_enabled = false
	holder.add_child(l)
	var fx := GPUParticles3D.new()
	fx.amount = 24
	fx.lifetime = 3.0
	fx.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 8, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 2.2
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.6
	pm.gravity = Vector3(0, 0.15, 0)
	pm.color_ramp = WorldFx._ramp_tex([Color(col.r, col.g, col.b, 0.0), Color(col.r, col.g, col.b, 1.0), Color(col.r, col.g, col.b, 0.0)])
	fx.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.vertex_color_use_as_albedo = true
	qm.albedo_color = Color(2.5, 2.5, 2.5)
	q.material = qm
	fx.draw_pass_1 = q
	holder.add_child(fx)
	return holder

func set_waystone_lit(stone_name: String, lit: bool) -> void:
	scenery.village.set_waystone_lit(stone_name, lit)

# ------------------------------------------------------------------------------------------ secrets
var _found_secrets := {}
var _secret_accum := 0.0
const SECRET_RADIUS := 6.0
const SECRETS := ["secret_waterfall_cave", "secret_hill_tunnel", "secret_hidden_glade", "secret_sunken_garden",
	"secret_hollow_oak", "secret_starfall_ruin"]

func _check_secrets(delta: float) -> void:
	_secret_accum += delta
	if _secret_accum < 0.5:
		return
	_secret_accum = 0.0
	var lp := get_tree().get_first_node_in_group("local_player") as Node3D
	if lp == null:
		return
	for sname in SECRETS:
		if _found_secrets.has(sname) or not _markers.has(sname):
			continue
		if lp.global_position.distance_to(_markers[sname]) < SECRET_RADIUS:
			_found_secrets[sname] = true
			secret_found.emit(sname)

# ------------------------------------------------------------------------------------------ grade
var _grade_mat: ShaderMaterial
## Full-screen colour grade + vignette, drawn under the HUD (canvas layer -1).
func _build_grade() -> void:
	var layer := CanvasLayer.new()
	layer.name = "WorldGrade"
	layer.layer = -1
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade_mat = ShaderMaterial.new()
	_grade_mat.shader = preload("res://src/world/shaders/grade.gdshader")
	rect.material = _grade_mat
	layer.add_child(rect)

# ------------------------------------------------------------------------------------------ night light
## A soft warm light that follows the local player at night so the world stays readable.
func _build_player_light() -> void:
	_player_light = OmniLight3D.new()
	_player_light.name = "PlayerNightLight"
	_player_light.light_color = Color(0.75, 0.8, 1.0)
	_player_light.omni_range = 9.0
	_player_light.omni_attenuation = 1.6
	_player_light.light_energy = 0.0
	_player_light.shadow_enabled = false
	_player_light.light_specular = 0.1
	add_child(_player_light)

func _process(delta: float) -> void:
	if _player_light == null:
		return
	_check_secrets(delta)
	var nf := sky.night_factor
	if _grade_mat:
		_grade_mat.set_shader_parameter("night", nf)
	var target: Node3D = null
	var lp := get_tree().get_first_node_in_group("local_player")
	if lp is Node3D:
		target = lp
	else:
		var cam := get_viewport().get_camera_3d()
		target = cam
	if target and nf > 0.02:
		_player_light.visible = true
		_player_light.global_position = target.global_position + Vector3(0, 2.6, 0)
		_player_light.light_energy = nf * 0.7
	else:
		_player_light.visible = false

# ------------------------------------------------------------------------------------------ navigation
## Navigation mesh for NPCs over the village, plots area and paths (baked on a thread at load).
func _build_navigation() -> void:
	nav = NavigationRegion3D.new()
	nav.name = "Navigation"
	var nm := NavigationMesh.new()
	nm.cell_size = 0.5
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 38.0
	nm.region_min_size = 4.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = &"world_nav_source"

	nm.geometry_collision_mask = 1
	nm.filter_baking_aabb = AABB(Vector3(-130, -6, -130), Vector3(260, 50, 260))   # v31: villagers live in the village; baking 800 m would take minutes
	nav.navigation_mesh = nm
	add_child(nav)
	add_to_group("world_nav_source")
	var t0 := Time.get_ticks_msec()
	nav.add_to_group("navmesh")
	nav.bake_finished.connect(func():
		nav_ready = true
		nav_baked.emit()
		if OS.get_cmdline_user_args().has("--world-timing"):
			print("[world] navmesh baked in %d ms, %d polygons" % [Time.get_ticks_msec() - t0, nav.navigation_mesh.get_polygon_count()]))
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, nm.cell_size)
	NavigationServer3D.map_set_cell_height(map, nm.cell_height)
	if OS.get_cmdline_user_args().has("--no-nav"):      # screenshot tours on the shared box: skip the bake (memory)
		return
	if DisplayServer.get_name() == "headless" and not OS.get_cmdline_user_args().has("--bake-nav"):
		return
	nav.bake_navigation_mesh(true)

# ------------------------------------------------------------------------------------------ edges
func _build_edge_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "EdgeWalls"
	add_child(body)
	var lim := 400.0
	for i in 4:
		var shape := BoxShape3D.new()
		var cs := CollisionShape3D.new()
		var horizontal := i < 2
		shape.size = Vector3(lim * 2.0 + 20.0, 400.0, 4.0) if horizontal else Vector3(4.0, 400.0, lim * 2.0 + 20.0)
		cs.shape = shape
		var sgn := -1.0 if i % 2 == 0 else 1.0
		cs.position = Vector3(0, 100, sgn * (lim + 2.0)) if horizontal else Vector3(sgn * (lim + 2.0), 100, 0)
		body.add_child(cs)
