extends RefCounted
## Look-dev turntable/contact-sheet for the environment art team.
## tools/godot.sh --shot /tmp/env.png 4 --script=res://tests/envart_steps.gd
## Env vars:  ENVART_SET=trees|stumps|rocks|buildings|decor|village|custom   ENVART_FILES=a.glb,b.glb (custom)
##            ENVART_RAW=1 (skip Lookdev.apply, to compare)   ENVART_NIGHT=1

const ENV := "res://assets/custom/environment/"

static func _set_files(set_name: String) -> Array:
	var out := []
	match set_name:
		"trees":
			for s in ["birch", "oak", "maple", "elder", "starwood"]:
				out.append(ENV + "trees/%s.glb" % s)
		"deco_trees":
			for s in ["blossom_tree", "willow", "fir", "oak"]:
				out.append(ENV + "trees/%s.glb" % s)
		"alltrees":
			for s in ["birch", "oak", "maple", "elder", "starwood", "blossom_tree", "willow", "fir"]:
				out.append(ENV + "trees/%s.glb" % s)
		"hero_trees":
			for s in ["oak", "birch", "fir", "willow"]:
				out.append(ENV + "trees/%s.glb" % s)
		"hero_props":
			for f in ["buildings/home_gate.glb", "rocks/cliff_b.glb", "rocks/boulder_l.glb", "decor/stone_steps.glb", "decor/fountain_grand.glb"]:
				out.append(ENV + f)
		"hero_v021":
			for f in ["trees/birch.glb", "trees/blossom_tree.glb", "trees/scenery_blossom.glb"]:
				out.append(ENV + f)
		"hero_bld":
			for s in ["bakery", "florist", "library", "tavern"]:
				out.append(ENV + "buildings/%s.glb" % s)
		"scenery":
			for s in ["scenery_broadleaf_a", "scenery_broadleaf_b", "scenery_broadleaf_c", "scenery_autumn", "scenery_fir", "fir"]:
				out.append(ENV + "trees/%s.glb" % s)
		"stumps":
			for s in ["birch", "oak", "maple", "elder", "starwood"]:
				out.append(ENV + "trees/%s_stump.glb" % s)
			for s in ["birch", "oak", "maple", "elder", "starwood"]:
				out.append(ENV + "trees/%s_fallen.glb" % s)
		"rocks":
			for s in ["stone", "copper", "iron", "gold", "crystal", "starstone"]:
				out.append(ENV + "rocks/%s.glb" % s)
			for s in ["stone", "copper", "iron", "gold", "crystal", "starstone"]:
				out.append(ENV + "rocks/%s_depleted.glb" % s)
		_:
			var dir := set_name
			if set_name == "custom":
				for f in OS.get_environment("ENVART_FILES").split(","):
					out.append(ENV + f)
				return out
			var d := DirAccess.open(ENV + dir)
			if d:
				var files := d.get_files()
				files.sort()
				for f in files:
					if f.ends_with(".glb"):
						out.append(ENV + dir + "/" + f)
	return out

static func run(tree: SceneTree) -> void:
	var sets := OS.get_environment("ENVART_SET").split(",", false)
	if sets.is_empty():
		sets = PackedStringArray(["trees"])
	for i in sets.size():
		await _run_set(tree, sets[i], i == sets.size() - 1)

static func _run_set(tree: SceneTree, set_name: String, last: bool) -> void:
	var old := tree.root.get_node_or_null("EnvartStage")
	if old:
		old.name = "EnvartStageOld"
		old.queue_free()
		await tree.process_frame
	var raw := OS.get_environment("ENVART_RAW") == "1"
	var night := OS.get_environment("ENVART_NIGHT") == "1"
	var root := tree.root
	var main := root.get_node_or_null("Main")
	# --- studio: silence the game world, keep only our stage
	var world := root.get_node_or_null("Main/WorldRoot/World")
	if set_name != "village" and world:
		world.process_mode = Node.PROCESS_MODE_DISABLED
		for n in world.find_children("*", "Node3D", true, false):
			if n.get_parent() == world:
				n.visible = false
		for n in world.find_children("*", "DirectionalLight3D", true, false):
			n.visible = false
	var wr := root.get_node_or_null("Main/WorldRoot")
	if wr and set_name != "village":
		for n in wr.get_children():
			if n is Node3D:
				n.visible = false
			elif n is CanvasLayer:
				n.visible = false
	var hud := root.get_node_or_null("Main/WorldRoot/HUD")
	if hud and hud is CanvasLayer:
		hud.visible = false
	var stage := Node3D.new()
	stage.name = "EnvartStage"
	root.add_child(stage)
	if set_name != "village":
		var env := Lookdev.environment()
		if night:
			env.ambient_light_energy = 0.35
			env.adjustment_brightness = 0.8
		for we in root.find_children("*", "WorldEnvironment", true, false):
			we.environment = env
		var sun := DirectionalLight3D.new()
		Lookdev.setup_sun(sun)
		sun.rotation_degrees = Vector3(-38, -35, 0)
		if night:
			sun.light_color = Color(0.55, 0.65, 1.0)
			sun.light_energy = 0.25
		stage.add_child(sun)
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(400, 400)
		ground.mesh = pm
		ground.material_override = Lookdev.textured("grass", 1.0, Color.WHITE, true) if Lookdev.has_texture_set("grass") \
				else Lookdev.material("toon", {"albedo": Color("#79AE48"), "noise_strength": 0.12, "noise_scale": 0.15})
		stage.add_child(ground)
	if set_name == "plaza":
		await _plaza_scene(tree, stage)
		return
	if OS.get_environment("ENVART_NOLOD") == "1":
		root.mesh_lod_threshold = 0.0     # "before" frames for the LOD comparison
	if OS.get_environment("ENVART_LODTHRESH") != "":
		root.mesh_lod_threshold = float(OS.get_environment("ENVART_LODTHRESH"))   # force coarse LODs (P80 audit)
	var files := _set_files(set_name)
	if OS.get_environment("ENVART_HERO") == "1" or set_name.begins_with("hero_"):
		await _hero_shots(tree, stage, files, raw)
		return
	# place in a row (wrap into rows of 6), knight for scale
	var x := 0.0
	var row_z := 0.0
	var row_depth := 0.0
	var count := 0
	var max_x := 0.0
	var max_h := 0.0
	var per_row := int(OS.get_environment("ENVART_ROW")) if OS.get_environment("ENVART_ROW") != "" else 6
	for f in files:
		var ps: PackedScene = load(f)
		if ps == null:
			push_warning("envart: missing " + f)
			continue
		var n: Node3D = ps.instantiate()
		stage.add_child(n)
		if not raw:
			Lookdev.apply(n, "default")
		_lod_report(n, f)
		var aabb := _aabb(n)
		x += -aabb.position.x
		n.position = Vector3(x, 0, row_z)
		x += aabb.end.x + 1.2
		max_x = maxf(max_x, x)
		max_h = maxf(max_h, aabb.size.y)
		row_depth = maxf(row_depth, aabb.size.z)
		var lbl := Label3D.new()
		lbl.text = f.get_file().get_basename()
		lbl.pixel_size = 0.004 * clampf(aabb.size.x, 1.5, 8.0)
		lbl.position = n.position + Vector3((aabb.position.x + aabb.end.x) * 0.5, -0.05, aabb.end.z + 0.6)
		lbl.rotation_degrees.x = -60
		lbl.modulate = Color(0.2, 0.15, 0.1)
		lbl.outline_size = 0
		stage.add_child(lbl)
		count += 1
		if count % per_row == 0:
			x = 0.0
			row_z += row_depth + 2.5
			row_depth = 0.0
	if set_name != "village" and OS.get_environment("ENVART_NOKNIGHT") != "1":
		var kp: PackedScene = load("res://assets/kaykit/characters/Knight.glb")
		var k: Node3D = kp.instantiate()
		stage.add_child(k)
		k.position = Vector3(-1.4, 0, 0)
		k.rotation_degrees.y = 20
		for mi in k.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if "Sword" in nm or "Shield" in nm or "Icosphere" in nm or "Helmet" in nm or "Cape" in nm:
				mi.visible = false
		var ap := k.find_children("*", "AnimationPlayer", true, false)
		if ap.size() > 0:
			(ap[0] as AnimationPlayer).play("Idle")
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.fov = 40
	var w := maxf(max_x, 4.0)
	var depth := row_z + row_depth
	var span := maxf(w, depth * 1.6)
	var dist := span * 0.62 + max_h * 0.7
	var target := Vector3(w * 0.5 - 1.0, max_h * 0.32, depth * 0.35)
	var cv := OS.get_environment("ENVART_CAM")
	if cv != "":
		var p := cv.split(",")
		cam.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		target = Vector3(float(p[3]), float(p[4]), float(p[5]))
	else:
		cam.position = target + Vector3(-0.1, 0.32, 1.0).normalized() * dist
	cam.look_at(target)
	cam.far = 1000
	cam.current = true
	await tree.create_timer(1.0).timeout
	await root.get_node("SmokeTest").snap("/tmp/env_%s%s.png" % [set_name, OS.get_environment("ENVART_SUFFIX")])
	var extra := OS.get_environment("ENVART_SHOT2")
	if extra != "":
		await root.get_node("SmokeTest").snap(extra.replace(".png", "_a.png"))
		cam.position = target + Vector3(0.5, 0.15, 1.0).normalized() * dist * 0.5
		cam.look_at(target)
		await tree.create_timer(0.3).timeout

## Prints triangle count and the Godot import LOD chain per model (confirms LODs exist).
static func _lod_report(n: Node3D, f: String) -> void:
	var tris := 0
	var low := 0
	var lods := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh as ArrayMesh
		if m == null:
			continue
		for s in m.get_surface_count():
			var t := m.surface_get_array_index_len(s) / 3
			tris += t
			var sd: Dictionary = RenderingServer.mesh_get_surface(m.get_rid(), s)
			var ll: Array = sd.get("lods", [])
			lods = maxi(lods, ll.size())
			var mn := t
			var vcount: int = int(sd.get("vertex_count", 0))
			for l in ll:
				var bytes := 0
				if l is Dictionary:
					bytes = (l.get("index_data", PackedByteArray()) as PackedByteArray).size()
				elif l is Array:
					for e in l:
						if e is PackedByteArray:
							bytes = (e as PackedByteArray).size()
				if bytes > 0:
					mn = mini(mn, bytes / (2 if vcount <= 65536 else 4) / 3)
			low += mn
	print("[envart-lod] %s tris %d, lod levels %d, lowest LOD %d tris" % [f.get_file(), tris, lods, low])

static func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var t := n.global_transform.affine_inverse() * m.global_transform
		var a := t * m.mesh.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out


## Hero review shots: each model alone, from the front (-Z) at gameplay distance (~10 m) and a 3 m close-up,
## plus a 3/4 view. Saves /tmp/env_hero_<name>_{far,close,side}.png
static func _hero_shots(tree: SceneTree, stage: Node3D, files: Array, raw: bool) -> void:
	var root := tree.root
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.fov = 50
	cam.far = 800
	cam.current = true
	for f in files:
		var ps: PackedScene = load(f)
		if ps == null:
			continue
		var n: Node3D = ps.instantiate()
		stage.add_child(n)
		if not raw:
			Lookdev.apply(n, "building")
		var a := _aabb(n)
		var c := a.get_center()
		var h := a.size.y
		var nm: String = String(f).get_file().get_basename()
		var views := {
			"far": [Vector3(c.x + 3.5, 1.9 + h * 0.25, a.position.z - maxf(10.0, h * 1.3)), Vector3(c.x, h * 0.42, c.z)],
			"close": [Vector3(c.x + 1.2, 2.0, a.position.z - 3.2), Vector3(c.x - 0.2, 1.7, a.position.z + 0.5)],
			"side": [Vector3(a.end.x + h * 0.7, h * 0.55, a.position.z - h * 0.75), Vector3(c.x, h * 0.38, c.z)],
			"crown": [Vector3(c.x + h * 0.3, h * 0.5, a.position.z - h * 0.35), Vector3(c.x, h * 0.72, c.z)],
			"trunk": [Vector3(c.x + 1.5, 2.2, a.position.z - 3.0), Vector3(c.x, 1.6, c.z)],
		}
		var only := OS.get_environment("ENVART_HEROVIEWS")
		if only == "" and RenderingServer.get_current_rendering_method() == "forward_plus":
			only = "far"      # software Vulkan is slow: one view per model unless asked
		# 1.86 m player-height figure beside every hero model
		var figpos := Vector3(a.position.x - 0.8, 0.0, a.position.z - 1.2)
		if OS.get_environment("ENVART_PLAYER") == "1":
			# the real player model (default appearance), facing the camera
			var cm := CharacterModel.new()
			cm.secondary_motion = false
			n.add_child(cm)
			cm.set_appearance(CharacterModel.default_appearance())
			cm.position = figpos
			cm.rotation.y = PI
		else:
			var fig := MeshInstance3D.new()
			var cap := CapsuleMesh.new()
			cap.radius = 0.24
			cap.height = 1.86
			fig.mesh = cap
			fig.material_override = Lookdev.toon_material(Color("#E9C9A8"))
			fig.position = figpos + Vector3(0, 0.93, 0)
			n.add_child(fig)
		for v in views:
			if only != "" and not (v in only.split(",")):
				continue
			cam.position = views[v][0]
			cam.look_at(views[v][1])
			await tree.create_timer(0.5).timeout
			await root.get_node("SmokeTest").snap("/tmp/env_hero_%s_%s.png" % [nm, v])
		n.queue_free()
		await tree.process_frame


## Golden-hour plaza vignette for review: fountain, topiary, globe lamps, benches, raised beds, hero buildings.
static func _plaza_scene(tree: SceneTree, stage: Node3D) -> void:
	var root := tree.root
	for c in stage.get_children():
		if c is DirectionalLight3D:
			c.rotation_degrees = Vector3(-14, -128, 0)
			c.light_color = Color("#FFB873")
			c.light_energy = 2.1
	for we in root.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = we.environment
		env.ambient_light_energy = 0.42
		env.ambient_light_color = Color("#8C86C8")
		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			var sm := env.sky.sky_material as ProceduralSkyMaterial
			sm.sky_top_color = Color("#5A8FD0")
			sm.sky_horizon_color = Color("#F2C68E")
			sm.ground_horizon_color = Color("#E8B98A")
	var plaza := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 12.5
	cm.bottom_radius = 12.5
	cm.height = 0.04
	cm.radial_segments = 64
	plaza.mesh = cm
	plaza.position.y = 0.01
	var pm: ShaderMaterial = Lookdev.textured("cobble", 1.0, Color("#D8C2BC"), true, "stone") if Lookdev.has_texture_set("cobble") \
			else Lookdev.material("stone", {"albedo": Color("#B39C80")})
	pm.set_shader_parameter("moss_amount", 0.0)       # paving: no moss caps (was reading lime)
	plaza.material_override = pm
	stage.add_child(plaza)
	var E := "res://assets/custom/environment/"
	var items := [
		["decor/fountain_grand.glb", Vector3(0, 0, 0), 0.0],
		["decor/lamp_globe.glb", Vector3(-7.6, 0, -7.0), 0.0], ["decor/lamp_globe.glb", Vector3(7.6, 0, -7.0), 0.0],
		["decor/lamp_globe.glb", Vector3(-7.6, 0, 7.0), 0.0], ["decor/lamp_globe.glb", Vector3(7.6, 0, 7.0), 0.0],
		["decor/topiary_ball.glb", Vector3(-6.6, 0, -3.4), 0.0], ["decor/topiary_ball.glb", Vector3(6.6, 0, -3.4), 0.0],
		["decor/topiary_cone.glb", Vector3(-6.6, 0, 3.4), 0.0], ["decor/topiary_double.glb", Vector3(6.6, 0, 3.4), 0.0],
		["decor/bench.glb", Vector3(-8.6, 0, 0), PI * 0.5], ["decor/bench.glb", Vector3(8.6, 0, 0), -PI * 0.5],
		["decor/bench.glb", Vector3(0, 0, -8.8), 0.0],
		["decor/raised_bed.glb", Vector3(-4.2, 0, -9.6), 0.0], ["decor/raised_bed_warm.glb", Vector3(4.2, 0, -9.6), 0.0],
		["decor/urn_planter.glb", Vector3(-10.0, 0, -6.0), 0.0], ["decor/urn_planter.glb", Vector3(10.0, 0, -6.0), 0.0],
		["buildings/bakery.glb", Vector3(-8.5, 0, 18.0), 0.0], ["buildings/cottage_rose.glb", Vector3(6.5, 0, 18.5), 0.0],
		["trees/oak.glb", Vector3(-18.0, 0, 8.0), 0.0], ["trees/blossom_tree.glb", Vector3(16.5, 0, 6.0), 0.0],
		["trees/maple.glb", Vector3(-18.0, 0, 24.0), 0.0], ["trees/birch.glb", Vector3(17.0, 0, 16.0), 0.0],
		["trees/scenery_broadleaf_a.glb", Vector3(-26.0, 0, 30.0), 0.0], ["trees/scenery_autumn.glb", Vector3(26.0, 0, 34.0), 0.0],
		["trees/scenery_fir.glb", Vector3(2.0, 0, 34.0), 0.0], ["trees/scenery_fir.glb", Vector3(-6.0, 0, 38.0), 1.0],
		["trees/scenery_broadleaf_b.glb", Vector3(12.0, 0, 36.0), 2.0],
		["decor/flowers_pink.glb", Vector3(-9.2, 0, -2.0), 0.0], ["decor/flowers_yellow.glb", Vector3(9.4, 0, -1.5), 0.0],
	]
	for it in items:
		var ps: PackedScene = load(E + String(it[0]))
		if ps == null:
			continue
		var n: Node3D = ps.instantiate()
		stage.add_child(n)
		n.position = it[1]
		n.rotation.y = it[2]
		Lookdev.apply(n, "building" if String(it[0]).begins_with("buildings") else "default")
		for lantern in n.find_children("Lantern", "Node3D", true, false):
			var o := OmniLight3D.new()
			o.light_color = Color("#FFC46B")
			o.light_energy = 1.2
			o.omni_range = 6.0
			lantern.add_child(o)
	# 1.86 m scale figure (player height) standing by the fountain
	var post := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 1.86
	post.mesh = cap
	post.position = Vector3(3.0, 0.93, -6.2)
	post.material_override = Lookdev.toon_material(Color("#E9C9A8"))
	stage.add_child(post)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.fov = 55
	cam.far = 600
	cam.current = true
	cam.position = Vector3(9.5, 4.2, -17.0)
	cam.look_at(Vector3(-0.5, 2.6, 3.0))
	await tree.create_timer(1.0).timeout
	await root.get_node("SmokeTest").snap("/tmp/env_plaza_golden.png")
	cam.position = Vector3(-3.5, 1.9, -10.5)
	cam.look_at(Vector3(0.3, 2.6, 0.0))
	await tree.create_timer(0.4).timeout
	await root.get_node("SmokeTest").snap("/tmp/env_plaza_close.png")
	if OS.get_environment("ENVART_NOPERF") == "1":
		return
	# performance probe with the plaza + heroes in view
	cam.position = Vector3(9.5, 4.2, -17.0)
	cam.look_at(Vector3(-0.5, 2.6, 3.0))
	await tree.create_timer(1.0).timeout
	var t0 := Time.get_ticks_usec()
	var nf := 24
	for i in nf:
		await RenderingServer.frame_post_draw
	var ms := float(Time.get_ticks_usec() - t0) / (1000.0 * nf)
	print("[envart-perf] plaza avg frame %.2f ms (%.1f fps), engine fps %d, primitives %d, draw calls %d, video mem %d MB" % [
		ms, 1000.0 / ms, Engine.get_frames_per_second(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
