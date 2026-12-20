extends Node3D
## Lightweight fishing screenshot test (no full world — used when the shared machine is too busy for
## the full tour in tests/fishing_steps.gd). A small shore + lake, the KayKit fallback player from
## tests/gameplay_fallback.gd, the real FishingManager. Saves /tmp/fishing_mini_*.png.
##   xvfb-run ... godot --path . --rendering-method gl_compatibility res://tests/fishing_mini_shot.tscn

const FB := preload("res://tests/gameplay_fallback.gd")
const SHORE_Z := 20.0

class MiniWorld extends Node3D:
	func height_at(_x: float, z: float) -> float:
		return 0.0 if z >= 20.0 else clampf(-0.4 - (20.0 - z) * 0.5, -3.5, 0.0)
	func is_water(x: float, z: float) -> bool:
		return height_at(x, z) < Layout.WATER_Y
	func get_spawn_points(kind: String) -> Array[Vector3]:
		var out: Array[Vector3] = []
		if kind == "fish_spot":
			out.append(Vector3(-2, Layout.WATER_Y, 13))
			out.append(Vector3(18, Layout.WATER_Y, 8))
		return out
	func water_kind_at(_x: float, _z: float) -> String:
		return "lake"
	func night_factor() -> float:
		return 0.0

var cam: Camera3D

func _ready() -> void:
	_build()
	_run.call_deferred()

func _mat(c: Color, a := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, a)
	m.roughness = 0.9
	if a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
	return m

func _build() -> void:
	var w := MiniWorld.new()
	w.name = "World"
	add_child(w)
	var ground := StaticBody3D.new()
	var gm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(200, 1, 100)
	gm.mesh = bm
	gm.material_override = _mat(Color("8cbf5a"))
	gm.position = Vector3(0, -0.5, SHORE_Z + 50)
	ground.add_child(gm)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	cs.position = gm.position
	ground.add_child(cs)
	add_child(ground)
	var bed := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	bed.mesh = pm
	bed.material_override = _mat(Color("c9b27a"))
	bed.position = Vector3(0, -3.5, -60)
	add_child(bed)
	var water := MeshInstance3D.new()
	var wm := PlaneMesh.new()
	wm.size = Vector2(200, 100)
	water.mesh = wm
	water.material_override = _mat(Color("3f9ac0"), 0.82)
	water.position = Vector3(0, Layout.WATER_Y, SHORE_Z - 50)
	add_child(water)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_color = Color("fff1d6")
	sun.shadow_enabled = true
	add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color("5aa7e0")
	psm.sky_horizon_color = Color("cfe6f2")
	sky.sky_material = psm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.glow_enabled = true
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 55
	add_child(cam)
	cam.make_current()

func _look(target: Vector3, offset: Vector3) -> void:
	cam.global_position = target + offset
	cam.look_at(target, Vector3.UP)

func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[fish-mini] saved ", path)

func _run() -> void:
	GameState.new_world("FishMini")
	GameState.profile = {"name": "Tester", "appearance": {}}
	GameState.world.time.minute = 11 * 60
	Inventory.clear()
	Skills.add_xp("fishing", Skills.xp_for_level(16))
	Inventory.add("fishing_rod_starsteel", 1)
	Inventory.add("star_lure", 12)
	Inventory.select(0)
	var me := FB.FallbackPlayer.new()
	me.name = "Tester"
	add_child(me)
	me.global_position = Vector3(0, 0.05, SHORE_Z + 1.0)
	me.face_towards(Vector3(0, 0, 0))
	var m := FishingManager.new()
	m.name = "Fishing"
	add_child(m)
	m.debug_fast = true
	# the fallback KayKit player only knows KayKit clip names
	m._anim_cache = {"cast": "1H_Ranged_Shoot", "wait": "1H_Ranged_Aiming", "reel": "1H_Ranged_Aiming", "land": "1H_Ranged_Reload", "show": "Cheer"}
	m.equip_bait("star_lure", false)
	await get_tree().create_timer(0.5).timeout
	var sid := m.spawn_special_pool({"kind": "shimmer", "pos": Vector3(0.5, 0, SHORE_Z - 5.5), "radius": 1.8, "bonus": 1, "charges": 5, "label": "Shimmering Pool"})
	m.spawn_special_pool({"kind": "golden", "pos": Vector3(9, 0, SHORE_Z - 8), "radius": 2.6, "bonus": 2, "label": "Golden Shoal"})
	await get_tree().create_timer(1.2).timeout
	var pp := m.pool_pos(sid)
	_look(pp, Vector3(3.0, 3.4, 5.0))
	await get_tree().create_timer(0.4).timeout
	await snap("/tmp/fishing_mini_pool.png")
	# gameplay-ish view behind the player
	_look(Vector3(0.5, 0.5, SHORE_Z - 4.0), Vector3(3.5, 4.0, 9.5))
	var info: Dictionary = m.find_cast(me)
	print("[fish-mini] cast info: ", info)
	await snap("/tmp/fishing_mini_hud.png")
	var s: FishingSession = m.start_fishing(me, info)
	if s == null:
		print("[fish-mini] no session")
		get_tree().quit(1)
		return
	s.auto_hook = true
	await get_tree().create_timer(0.75).timeout
	await snap("/tmp/fishing_mini_cast.png")
	await get_tree().create_timer(1.0).timeout
	await snap("/tmp/fishing_mini_wait.png")
	var t := 0.0
	while is_instance_valid(s) and s.state != "reel" and t < 15.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	if is_instance_valid(s) and s.reel:
		s.reel._force_hold = 1
		await get_tree().create_timer(0.9).timeout
		await snap("/tmp/fishing_mini_reel.png")
		print("[fish-mini] hooked ", s.fish.id, " tier ", s.fish.tier, " pool ", s.pool_id)
		s.reel.sim.progress = 1.0
		s.reel._finish(true)
		await get_tree().create_timer(0.5).timeout
		await snap("/tmp/fishing_mini_land.png")
		await get_tree().create_timer(1.5).timeout
		await snap("/tmp/fishing_mini_reveal.png")
		await get_tree().create_timer(3.0).timeout
	else:
		print("[fish-mini] never reached the reel")
	print("[fish-mini] star_lure left ", Inventory.count("star_lure"), " journal ", FishingJournal.species_caught())
	for id in ["minnow", "perch", "trout", "salmon", "koi", "moonfish"]:
		FishingJournal.record(id, FishingSpecies.roll_size(FishingSpecies.get_fish(id), 3, false))
	var j = load("res://src/fishing/fishing_journal_ui.gd").new()
	get_tree().root.add_child(j)
	await get_tree().create_timer(0.8).timeout
	await snap("/tmp/fishing_mini_journal.png")
	j.close()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
