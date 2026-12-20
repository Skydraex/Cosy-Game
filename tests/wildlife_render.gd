extends SceneTree
## Standalone wildlife render test, independent of the other teams' world (fake flat valley + lake):
##   xvfb-run -a -s "-screen 0 1600x900x24" tools/godot.sh --rendering-driver opengl3 \
##       --rendering-method gl_compatibility --resolution 1600x900 -s res://tests/wildlife_render.gd
## Saves /tmp/wl/r_*.png: lineup, meadow (rabbits/deer living), flee, lake (ducks + wakes), frogs, birds, night owl.

const OUT := "/tmp/wl/"
const FAKE_WORLD := """
extends Node3D
var sky = null
var hour_override := -1.0
func height_at(x: float, z: float) -> float:
	var d := Vector2(x, z).distance_to(Vector2(Layout.LAKE.center.x, Layout.LAKE.center.z))
	var lake := clampf((Layout.LAKE.radius + 4.0 - d) / 6.0, 0.0, 1.0)
	return 0.3 * sin(x * 0.05) * cos(z * 0.04) - lake * 3.0
func is_water(x: float, z: float) -> bool:
	return height_at(x, z) < Layout.WATER_Y
func get_spawn_points(kind: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 10:
		out.append(Vector3(20 + i * 4, 0, -20 - i * 3))
	return out
func is_night() -> bool:
	return false
"""

var wl: Node3D
var gs: Node
var cam: Camera3D
var sun: DirectionalLight3D
var env: WorldEnvironment
var player: CharacterBody3D

func _initialize() -> void:
	_run.call_deferred()

func _snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OUT + "r_" + nm + ".png")
	printerr("[wlr] saved ", nm)

func _wait(s: float) -> void:
	await create_timer(s).timeout

func _set_hour(h: float) -> void:
	gs.world.time.minute = int(h * 60.0)
	var night := h >= 20.5 or h < 5.0
	sun.light_energy = 0.25 if night else 1.4
	sun.light_color = Color(0.55, 0.65, 1.0) if night else Color("#FFE7C2")
	sun.rotation_degrees = Vector3(-50 if not night else -60, -30, 0)
	env.environment.ambient_light_energy = 0.35 if night else 1.0
	env.environment.background_energy_multiplier = 0.15 if night else 1.0

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	gs = root.get_node("GameState")
	gs.in_game = false
	var wr := Node3D.new()
	wr.name = "WorldRoot"
	root.add_child(wr)
	var ws := GDScript.new()
	ws.source_code = FAKE_WORLD
	ws.reload()
	var w: Node3D = ws.new()
	w.name = "World"
	w.add_to_group("world")
	wr.add_child(w)
	# ground: a big subdivided plane following height_at, green; water plane over the lake
	var pm := PlaneMesh.new()
	pm.size = Vector2(420, 420)
	pm.subdivide_width = 140
	pm.subdivide_depth = 140
	var st := SurfaceTool.new()
	st.create_from(pm, 0)
	var arr := st.commit_to_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i].y = w.height_at(verts[i].x, verts[i].z)
	arr[Mesh.ARRAY_VERTEX] = verts
	var gm := ArrayMesh.new()
	gm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var g := MeshInstance3D.new()
	g.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.5, 0.75, 0.35)
	gmat.roughness = 1.0
	g.material_override = gmat
	wr.add_child(g)
	var body := StaticBody3D.new()
	wr.add_child(body)
	var wp := MeshInstance3D.new()
	var wpm := PlaneMesh.new()
	wpm.size = Vector2(Layout.LAKE.radius * 2.4, Layout.LAKE.radius * 2.4)
	wp.mesh = wpm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.35, 0.65, 0.8)
	wmat.roughness = 0.15
	wp.material_override = wmat
	wp.position = Vector3(Layout.LAKE.center.x, Layout.WATER_Y, Layout.LAKE.center.z)
	wr.add_child(wp)
	# a little cottage-sized box with a pitched roof near the village so birds/owls find a perch
	for k in 3:
		var hb := MeshInstance3D.new()
		var pr := PrismMesh.new()
		pr.size = Vector3(6, 3, 8)
		hb.mesh = pr
		hb.position = Vector3(-10 + k * 12, 4.5, -16)
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color(0.75, 0.45, 0.4)
		hb.material_override = hm
		wr.add_child(hb)
		var bx := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(6, 3, 8)
		bx.mesh = bm
		bx.position = Vector3(-10 + k * 12, 1.5, -16)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.95, 0.9, 0.8)
		bx.material_override = bmat
		wr.add_child(bx)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(6, 6, 8)
		cs.shape = sh
		cs.position = Vector3(-10 + k * 12, 3, -16)
		body.add_child(cs)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	wr.add_child(sun)
	env = WorldEnvironment.new()
	if ClassDB.class_exists("Lookdev") or ResourceLoader.exists("res://src/lookdev/lookdev.gd"):
		env.environment = load("res://src/lookdev/lookdev.gd").environment()
	else:
		env.environment = Environment.new()
	wr.add_child(env)
	player = CharacterBody3D.new()
	player.add_to_group("player")
	wr.add_child(player)
	cam = Camera3D.new()
	cam.fov = 50
	wr.add_child(cam)
	cam.current = true
	_set_hour(10.0)
	wl = load("res://src/wildlife/wildlife_manager.gd").new()
	wr.add_child(wl)
	for i in 6:
		await physics_frame
	await _wait(0.5)
	printerr("[wlr] perches ", wl.perch_groups.size(), " high ", wl.high_perches.size())

	# ---------------------------------------------------------------- lineup
	var names := ["rabbit", "rabbit_grey", "rabbit_cream", "squirrel", "hedgehog", "frog", "duck_male", "duck_female",
		"duckling", "bird_robin", "bird_blue", "bird_yellow", "magpie", "owl", "fox", "deer"]
	var holder := Node3D.new()
	wr.add_child(holder)
	var base := Vector3(-60, 0, 60)
	player.position = base + Vector3(0, 0, 200)
	var x := 0.0
	for nm in names:
		var m: Node3D = load("res://src/wildlife/wl_assets.gd").instance(nm)
		holder.add_child(m)
		m.scale = Vector3.ONE * 1.4
		m.position = base + Vector3(x, w.height_at(base.x + x, base.z), 0)
		m.rotation.y = PI * 0.15
		x += 0.75 if nm != "deer" else 1.2
	cam.position = base + Vector3(5.4, 1.3, 6.4)
	cam.look_at(base + Vector3(5.4, 0.45, 0))
	await _wait(0.4)
	await _snap("lineup")
	cam.position = base + Vector3(1.3, 0.55, 2.0)
	cam.look_at(base + Vector3(1.3, 0.3, 0))
	await _snap("lineup_close")
	holder.queue_free()

	# ---------------------------------------------------------------- meadow
	_set_hour(8.0)
	var mc: Vector3 = Layout.MEADOW.center
	player.position = mc + Vector3(-25, 0, 0)
	await _wait(4.0)
	var best = _nearest(mc + Vector3(-25, 0, 0), ["rabbit", "deer"])
	printerr("[wlr] meadow ", wl.counts())
	if best:
		cam.position = best.position + Vector3(3.2, 1.6, 3.2)
		cam.look_at(best.position + Vector3(0, 0.3, 0))
	await _snap("meadow")
	if best:
		cam.position = best.position + Vector3(1.3, 0.5, 1.2)
		cam.look_at(best.position + Vector3(0, 0.25, 0))
	await _wait(0.3)
	await _snap("meadow_close")
	# sprint at it
	if best:
		var bp: Vector3 = best.position
		player.position = bp + Vector3(3, 0, 3)
		player.velocity = Vector3(-6, 0, -6)
		cam.position = bp + Vector3(4.5, 2.0, 4.5)
		cam.look_at(bp)
		await _wait(0.35)
		await _snap("flee")
		player.velocity = Vector3.ZERO

	# ---------------------------------------------------------------- birds over the village
	_set_hour(10.5)
	player.position = Vector3(0, 0, 25)
	await _wait(2.5)
	var fl = wl.flocks[0]
	var b0: Vector3 = fl.birds[0].position
	printerr("[wlr] flock state ", fl.state, " at ", b0)
	cam.position = b0 + Vector3(2.5, 1.6, 3.0)
	cam.look_at(b0)
	await _snap("birds_perched")
	wl.scare_all_near(b0, 20.0)
	await _wait(1.0)
	cam.position = b0 + Vector3(6, 2, 8)
	cam.look_at(fl.birds[0].position)
	await _snap("birds_scatter")
	await _wait(3.0)
	var bp2: Vector3 = fl.birds[0].position
	cam.position = bp2 + Vector3(4, -1.0, 6)
	cam.look_at(bp2)
	await _snap("birds_flying")

	# ---------------------------------------------------------------- lake
	_set_hour(16.0)
	var d0 = wl.ducks[0]
	player.position = Vector3(Layout.LAKE.center.x, 0, Layout.LAKE.center.z - Layout.LAKE.radius - 12)
	await _wait(3.0)
	var dp: Vector3 = d0.position
	cam.position = dp + Vector3(2.6, 1.4, 3.0)
	cam.look_at(dp)
	await _snap("lake_ducks")
	for k in 40:
		await process_frame
	dp = d0.position
	cam.position = dp + Vector3(5, 4, 6)
	cam.look_at(dp)
	await _snap("lake_wide")
	# dabble close-up: force mum to tip up
	d0._set_state("dabble", 2.5)
	await _wait(0.8)
	dp = d0.position
	cam.position = dp + Vector3(1.6, 0.7, 1.6)
	cam.look_at(dp)
	await _snap("lake_dabble")

	# ---------------------------------------------------------------- frogs at dusk
	_set_hour(19.0)
	if wl.frogs.size() > 0:
		var f = wl.frogs[0]
		player.position = f.pad_pos + Vector3(0, 0, -30)
		await _wait(2.0)
		f._set_state("croak", 0.0)
		f.croak_n = 3
		await _wait(0.25)
		cam.position = f.pad_pos + Vector3(1.2, 0.8, 1.3)
		cam.look_at(f.pad_pos + Vector3(0, 0.1, 0))
		await _snap("frogs")

	# ---------------------------------------------------------------- night owl
	_set_hour(23.0)
	player.position = Vector3(0, 0, 10)
	await _wait(2.0)
	printerr("[wlr] night ", wl.counts())
	for o in wl.owls:
		var ob = o.birds[0]
		if ob.visible:
			cam.position = ob.position + Vector3(1.6, 0.2, 2.0)
			cam.look_at(ob.position + Vector3(0, 0.3, 0))
			await _snap("night_owl")
			break

	# ---------------------------------------------------------------- sky passage
	_set_hour(12.0)
	player.position = Vector3(0, 0, 25)
	wl.debug_passage(Vector3(1, 0, 0), -15.0)
	await _wait(4.5)
	var pc: Vector3 = wl.passage.center
	cam.position = Vector3(pc.x - 22, 6, pc.z + 25)
	cam.look_at(pc)
	await _snap("sky_passage")
	printerr("[wlr] done")
	quit()

func _nearest(p: Vector3, kinds: Array):
	var best = null
	var bd := INF
	for c in wl.active:
		if kinds.has(c.species) and c.position.distance_to(p) < bd:
			bd = c.position.distance_to(p)
			best = c
	return best
