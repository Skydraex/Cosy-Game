extends Node3D
## Hair coverage + hat fit check (hairkit): every kit style (columns) x no hat + every hat (rows), heads only, per body build.
##   xvfb-run ... res://tests/hair_grid.tscn -- --out=/tmp/hair_grid [--builds=slim,sturdy,elder,child] [--kit_face]
## Saves <out>/<build>_front.png and <build>_back.png (1600 x 200*rows). Prints "HAIRGRID ..." lines.
const CELL := 0.40
const ROW := 0.52        # taller rows: long hair hangs below the head

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if Engine.has_meta("hair_args"): args = Engine.get_meta("hair_args")      # tests/hair_all.gd runs several in one engine start
	var out := String(args.get("out", "/tmp/hair_grid"))
	DirAccess.make_dir_recursive_absolute(out)
	if args.has("kit_face"):
		load("res://assets/custom/characters/v2/charart_v2.gd").use_face_kit = true
	var o := CharacterModel.get_options()
	var hats: Array = ["none"]
	var hairs: Array = []
	var bodies: Array = []
	for c in o.categories:
		if c.id == "hat": hats = c.options.map(func(x): return x.id)
		if c.id == "hair": hairs = c.options.map(func(x): return x.id)
		if c.id == "body": bodies = c.options.map(func(x): return x.id)
	if args.has("builds"): bodies = Array(String(args.builds).split(","))
	if args.has("hats"): hats = Array(String(args.hats).split(","))      # fewer rows = less memory (software Vulkan)
	print("HAIRGRID hairs=", hairs)
	print("HAIRGRID hats=", hats)
	var vp := SubViewport.new()
	vp.size = Vector2i(200 * hairs.size(), 260 * hats.size())
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.74, 0.72, 0.76)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -155, 0)
	sun.light_energy = 1.0
	vp.add_child(sun)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ROW * hats.size()
	cam.position = Vector3(CELL * (hairs.size() - 1) * 0.5, -ROW * (hats.size() - 1) * 0.5 - 0.1, 9.0)
	cam.current = true
	var colors := ["#5a2f1c", "#8a4b2a", "#b9b9c2", "#4a2a1c", "#c8622a", "#b5482a", "#2b1a14", "#e3c27a"]
	# One hat row at a time (8 characters in memory: the software Vulkan driver ran out of memory with 32+), rows stitched.
	vp.size = Vector2i(200 * hairs.size(), 260)
	cam.size = ROW
	cam.position = Vector3(CELL * (hairs.size() - 1) * 0.5, -0.04, 9.0)
	for b in bodies:
		var sheets := {}
		for r in hats.size():
			var models: Array = []
			for c in hairs.size():
				var m := CharacterModel.new()
				vp.add_child(m)
				var ap := CharacterModel.default_appearance()
				ap["body"] = b
				ap["hair"] = hairs[c]
				ap["hat"] = hats[r]
				ap["hair_color"] = colors[c % colors.size()]
				ap["hat_color"] = "#7fa6c9"
				m.set_appearance(ap)
				m.secondary_motion = false
				# heads only: hide the body below the neck and the clothes
				for n in m.skeleton.get_children():
					if n is MeshInstance3D:
						var nm := String(n.name)
						if nm.begins_with("Body_") and nm != "Body_Head": n.visible = false
				for cat in ["top", "legs", "shoes", "acc"]:
					for n in m._part_nodes.get(cat, []):
						if n is Node3D: n.visible = false
				models.append([m, c])
			await get_tree().process_frame
			await get_tree().process_frame
			for view in [["front", -25.0], ["back", 155.0]]:
				for e in models:
					var m: CharacterModel = e[0]
					m.rotation.y = deg_to_rad(view[1])
					m.position = Vector3.ZERO
				await get_tree().process_frame
				await get_tree().process_frame
				for e in models:
					var m: CharacterModel = e[0]
					var hp := m.head_position()
					m.position = Vector3(CELL * e[1] - hp.x, -(hp.y + 0.03), -hp.z)
				await get_tree().create_timer(0.4).timeout
				await RenderingServer.frame_post_draw
				var row_img := vp.get_texture().get_image()
				if not sheets.has(view[0]):
					sheets[view[0]] = Image.create(row_img.get_width(), row_img.get_height() * hats.size(), false, row_img.get_format())
				(sheets[view[0]] as Image).blit_rect(row_img, Rect2i(Vector2i.ZERO, row_img.get_size()), Vector2i(0, row_img.get_height() * r))
			for e in models: (e[0] as Node).queue_free()
			await get_tree().process_frame
			await get_tree().process_frame
		for v in sheets:
			(sheets[v] as Image).save_png("%s/%s_%s.png" % [out, b, v])
			print("HAIRGRID saved ", b, " ", v)
	print("HAIRGRID done")
	_finish()


func _finish() -> void:
	if Engine.has_meta("hair_args"): queue_free()
	else: get_tree().quit()
