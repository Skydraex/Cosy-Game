class_name UiMenuBackdrop
extends Node3D
## Soft 3D diorama behind the main menu: a tiny KayKit hamlet at golden hour with a slowly
## orbiting camera. Kept intentionally light (a few dozen meshes, one shadowed light).

const K := "res://assets/kaykit/medieval/"

var camera: Camera3D
var _t := 0.0
var orbit_speed := 0.035
var radius := 6.4
var height := 1.9
var focus := Vector3(0, 0.2, 0)

func _ready() -> void:
	_env()
	_ground()
	_props()
	camera = Camera3D.new()
	camera.fov = 42
	camera.current = true
	add_child(camera)
	_t = 0.6
	_update_cam()

func _env() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("7fb3e0")
	sky_mat.sky_horizon_color = Color("ffd9a8")
	sky_mat.ground_horizon_color = Color("f2c894")
	sky_mat.ground_bottom_color = Color("8a9a6a")
	sky_mat.sun_angle_max = 30
	sky_mat.sky_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.glow_enabled = false
	env.glow_intensity = 0.25
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_light_color = Color("e9cfa8")
	env.fog_aerial_perspective = 0.4
	env.fog_density = 0.018
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffcf94")
	sun.light_energy = 1.15
	sun.rotation_degrees = Vector3(-24, -50, 0)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 40
	add_child(sun)

func _ground() -> void:
	var g := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 60; m.bottom_radius = 60; m.height = 0.2; m.radial_segments = 64
	g.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("6fae4f")
	mat.roughness = 1.0
	g.material_override = mat
	g.position.y = -0.1
	add_child(g)
	# a dirt path patch in the middle
	var p := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 1.3; pm.bottom_radius = 1.3; pm.height = 0.02; pm.radial_segments = 40
	p.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("d9b98a")
	p.material_override = pmat
	p.position = Vector3(0.4, 0.005, 0.6)
	p.scale = Vector3(1.3, 1, 0.9)
	add_child(p)

func _place(path: String, pos: Vector3, rot_y := 0.0, s := 1.0) -> Node3D:
	var full := K + path
	if not ResourceLoader.exists(full): return null
	var ps: PackedScene = load(full)
	if ps == null: return null
	var n: Node3D = ps.instantiate()
	n.position = pos
	n.rotation.y = deg_to_rad(rot_y)
	n.scale = Vector3.ONE * s
	add_child(n)
	return n

func _props() -> void:
	_place("buildings/blue/building_home_A_blue.gltf", Vector3(-2.2, 0, -1.6), 25)
	_place("buildings/yellow/building_windmill_yellow.gltf", Vector3(3.0, 0, -3.2), -20)
	_place("buildings/red/building_home_B_red.gltf", Vector3(-4.8, 0, 1.6), 70)
	_place("buildings/green/building_well_green.gltf", Vector3(1.3, 0, 0.9), 10, 0.8)
	_place("buildings/green/building_market_green.gltf", Vector3(4.6, 0, 1.8), -60)
	var trees := [
		["decoration/nature/trees_A_large.gltf", Vector3(-6.5, 0, -4.5), 0.0],
		["decoration/nature/trees_B_large.gltf", Vector3(7.2, 0, -5.0), 40.0],
		["decoration/nature/trees_A_medium.gltf", Vector3(-1.0, 0, -5.4), 80.0],
		["decoration/nature/tree_single_A.gltf", Vector3(1.0, 0, -2.0), 0.0],
		["decoration/nature/tree_single_B.gltf", Vector3(-3.6, 0, 3.6), 0.0],
		["decoration/nature/trees_B_medium.gltf", Vector3(6.8, 0, 4.8), 120.0],
		["decoration/nature/trees_A_small.gltf", Vector3(-7.4, 0, 4.0), 30.0],
		["decoration/nature/tree_single_A.gltf", Vector3(3.8, 0, 5.6), 0.0],
		["decoration/nature/trees_B_small.gltf", Vector3(-0.6, 0, 6.8), 0.0],
		["decoration/nature/trees_A_medium.gltf", Vector3(9.5, 0, 0.5), 200.0],
		["decoration/nature/trees_B_large.gltf", Vector3(-9.6, 0, -0.6), 10.0],
	]
	for t in trees:
		_place(t[0], t[1], t[2])
	for h in [["hills_A_trees.gltf", Vector3(-14, 0, -14), 0.0, 2.2], ["hills_B_trees.gltf", Vector3(13, 0, -15), 60.0, 2.4],
			["mountain_A_grass_trees.gltf", Vector3(0, 0, -24), 0.0, 3.2], ["hills_C_trees.gltf", Vector3(18, 0, 6), 120.0, 2.4],
			["mountain_B_grass_trees.gltf", Vector3(-20, 0, 8), 40.0, 3.0], ["hills_A_trees.gltf", Vector3(4, 0, 17), 200.0, 2.4],
			["mountain_C_grass_trees.gltf", Vector3(-10, 0, 18), 0.0, 2.8]]:
		_place("decoration/nature/" + h[0], h[1], h[2], h[3])
	_place("decoration/props/barrel.gltf", Vector3(-0.8, 0, -0.5), 0)
	_place("decoration/props/crate_A_small.gltf", Vector3(-0.3, 0, -0.9), 20)
	_place("decoration/props/wheelbarrow.gltf", Vector3(2.4, 0, 2.6), -40)
	_place("decoration/props/sack.gltf", Vector3(3.3, 0, 2.2), 0)
	_place("decoration/props/resource_lumber.gltf", Vector3(-3.0, 0, 0.6), 30)
	_place("decoration/props/flag_yellow.gltf", Vector3(0.2, 0, 2.6), 0)
	for i in 6:
		var c := _place("decoration/nature/cloud_big.gltf" if i % 2 == 0 else "decoration/nature/cloud_small.gltf",
			Vector3(cos(i * 1.1) * 22, 9.0 + (i % 3), sin(i * 1.1) * 22 - 8), i * 40.0, 1.6)
		if c: c.set_meta("cloud", i)
	# flowers scattered on the meadow
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var cols := [Color("fff3b0"), Color("ffffff"), Color("f7a6c2"), Color("c6b3ff"), Color("ffd166")]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sm := SphereMesh.new()
	sm.radius = 0.06; sm.height = 0.1; sm.radial_segments = 6; sm.rings = 3
	mm.mesh = sm
	mm.instance_count = 260
	for i in mm.instance_count:
		var a := rng.randf() * TAU
		var r := rng.randf_range(2.5, 14.0)
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(cos(a) * r, 0.04, sin(a) * r)))
		mm.set_instance_color(i, cols[rng.randi() % cols.size()])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.roughness = 0.8
	mmi.material_override = fm
	add_child(mmi)

func _process(delta: float) -> void:
	_t += delta * orbit_speed
	_update_cam()
	for c in get_children():
		if c.has_meta("cloud"):
			c.position.x += delta * 0.25
			if c.position.x > 26: c.position.x = -26

func _update_cam() -> void:
	if camera == null: return
	var bob := sin(_t * 7.0) * 0.12
	camera.position = focus + Vector3(cos(_t) * radius, height + bob, sin(_t) * radius)
	camera.look_at(focus + Vector3(0, 0.75, 0))
