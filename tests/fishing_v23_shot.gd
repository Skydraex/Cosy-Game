extends Node3D
## SPEC v23 review frames (Forward+): the aim indicator (open water, inside a pool, on land), the three pool types'
## bubbles, and find showcases (chest, boot, bottle). Same light shore + lake as fishing_mini_shot.gd.
## Saves /tmp/fishing_v23_*.png.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan --rendering-method forward_plus \
##     --resolution 1600x900 res://tests/fishing_v23_shot.tscn
const FishingFinds := preload("res://src/fishing/fishing_finds.gd")
const FishingShowcase := preload("res://src/fishing/fishing_showcase.gd")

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
	print("[fish-v23] saved ", path)

func _run() -> void:
	GameState.new_world("FishV23Shot")
	GameState.profile = {"name": "Tester", "appearance": {}}
	GameState.world.time.minute = 16 * 60
	Inventory.clear()
	Skills.add_xp("fishing", Skills.xp_for_level(16))
	Inventory.add("fishing_rod_iron", 1)
	Inventory.add("glow_grub", 12)
	Inventory.select(0)
	var me := FB.FallbackPlayer.new()
	me.name = "Tester"
	add_child(me)
	Net.player_nodes[Net.my_id()] = me
	me.global_position = Vector3(0, 0.05, SHORE_Z + 1.0)
	me.face_towards(Vector3(0, 0, 0))
	var m := FishingManager.new()
	m.name = "Fishing"
	add_child(m)
	m.debug_fast = true
	m._anim_cache = {"cast": "1H_Ranged_Shoot", "wait": "1H_Ranged_Aiming", "reel": "1H_Ranged_Aiming", "land": "1H_Ranged_Reload", "show": "Cheer"}
	await get_tree().create_timer(0.5).timeout
	var pd := m.spawn_special_pool({"kind": "shimmer", "pos": Vector3(-6, 0, SHORE_Z - 6), "radius": 1.7, "ptype": "darting", "minutes": 999})
	var ph := m.spawn_special_pool({"kind": "shimmer", "pos": Vector3(0.5, 0, SHORE_Z - 7), "radius": 2.1, "ptype": "heavy", "minutes": 999})
	var pg := m.spawn_special_pool({"kind": "shimmer", "pos": Vector3(7, 0, SHORE_Z - 6), "radius": 1.9, "ptype": "glimmer", "minutes": 999})
	for id in [pd, ph, pg]:
		var d: Dictionary = GameState.world.fishing.pools[id]
		d.bx = d.ax
		d.bz = d.az
	await get_tree().create_timer(2.0).timeout
	for pair in [[pd, "darting"], [ph, "heavy"], [pg, "glimmer"]]:
		_look(m.pool_pos(pair[0]), Vector3(1.6, 2.6, 3.4))
		await get_tree().create_timer(0.7).timeout
		await snap("/tmp/fishing_v23_pool_%s.png" % pair[1])
	# ---- aim indicator: behind-the-shoulder view, three cases
	var view := func() -> void:
		_look(me.global_position + Vector3(0, 0.8, -4.0), Vector3(2.2, 2.6, 7.5))
	m.begin_aim()
	var to_pool := m.pool_pos(ph) - me.global_position
	to_pool.y = 0.0
	for c in [["open", Vector3(-0.35, 0, -1), 0.45], ["pool", to_pool, 0.0], ["land", Vector3(1, 0, 0.15), 0.6]]:
		m.aim_dir = (c[1] as Vector3).normalized()
		m.aim_hold = float(c[2])
		if c[0] == "pool":     # hold just long enough for the ring to sit in the middle of the heavy pool
			var lo := 0.0
			var hi := 4.0
			for k in 30:
				m.aim_hold = (lo + hi) * 0.5
				var d := Vector2(m.aim_point_now().x - me.global_position.x, m.aim_point_now().z - me.global_position.z).length()
				if d < to_pool.length(): lo = m.aim_hold
				else: hi = m.aim_hold
		m.set_process(false)        # freeze the hold while we frame it
		m._update_aim(0.0)
		m.aim._process(0.3)
		view.call()
		await get_tree().create_timer(0.35).timeout
		m.aim._process(0.016)
		await snap("/tmp/fishing_v23_aim_%s.png" % c[0])
		m.set_process(true)
	m.cancel_aim()
	await get_tree().create_timer(0.4).timeout
	# ---- find showcases
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var finds := [FishingFinds.roll_chest(rng), FishingFinds._base("worn_boot", [["worn_boot", 1]]),
		FishingFinds.roll_bottle({"recipes_open": ["fishermans_stew"]}, rng)]
	finds[2] = FishingFinds.roll_bottle({"recipes_open": []}, rng)
	for f in finds:
		var sc = FishingShowcase.start(m, me, m.find_showcase_info(f))
		var total := 0.0
		var times: Dictionary = (f.pose as Dictionary).get("times", {})
		for k in times: total += float(times[k])
		await get_tree().create_timer(maxf(0.8, float(times.get("lift", 0.4)) + float(times.get("present", 0.5)) + 0.35)).timeout
		await snap("/tmp/fishing_v23_find_%s.png" % String(f.id))
		if sc and is_instance_valid(sc):
			await sc.finished
		m.grant_find(f)
		await get_tree().create_timer(0.4).timeout
	print("[fish-v23] bag: pouches ", Inventory.count("old_coin_pouch"), " boots ", Inventory.count("worn_boot"))
	get_tree().quit()
