extends Node3D
## facecustom + eyeface: the eye/face KIT head with the face layer at DEFAULT options, for side-by-side comparison with the approved
## Cycles bust (team/review/eyekit_6_bust.png). Shots: close (0.75 m, slim), 3 m and 8 m rows of slim / sturdy / elder / child.
##   xvfb-run -a tools/godot.sh --rendering-driver vulkan --rendering-method forward_plus --resolution 1600x900 \
##     res://tests/face_kit_compare.tscn -- --out=/tmp/fc/kit [--makeup]      (--makeup: 4 presets instead of defaults)
const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")
var out := "/tmp/fc/kit"
var cam: Camera3D

func _ready() -> void:
	var makeup := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a == "--makeup": makeup = true
	load("res://assets/custom/characters/v2/charart_v2.gd").use_face_kit = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("7d748c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9c0e6")
	env.environment.ambient_light_energy = 0.42
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe6c0")
	key.light_energy = 1.05
	key.rotation_degrees = Vector3(-28, 28, 0)
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("9a94d0")
	fill.light_energy = 0.4
	fill.rotation_degrees = Vector3(-8, -55, 0)
	add_child(fill)
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	var bodies := ["slim", "sturdy", "elder", "child"]
	var presets := ["rosebud", "maple", "poppy", "juniper"]
	var models := []
	for i in bodies.size():
		var a := CharacterModel.default_appearance()
		a.body = bodies[i]
		a.hair = "ca_hk_long_waves"
		a.hat = "none"
		a.hair_color = "#7a4a2c"
		a.eye_color = "#2e8049"
		a.face = FaceStyle.default_face()
		if makeup:
			var hc: String = a.hair_color
			a = FaceStyle.with_preset(a, presets[i])
			a.hair_color = hc
		var m := CharacterModel.new()
		m.secondary_motion = false
		add_child(m)
		m.set_appearance(a)
		m.position = Vector3((i - 1.5) * 0.62, 0, 0)
		models.append(m)
	await get_tree().create_timer(0.6).timeout
	var hy: float = models[0].head_position().y + 0.08
	await _shot(Vector3(models[0].position.x + 0.05, hy, 0.75), Vector3(models[0].position.x, hy - 0.01, 0), 34.0, "_close")
	await _shot(Vector3(0, hy - 0.12, 3.0), Vector3(0, hy - 0.2, 0), 44.0, "_3m")
	for i in models.size():      # 3 m, long lens: each head as the player sees it when zoomed in / in the creator
		var h: float = models[i].head_position().y + 0.06
		await _shot(Vector3(models[i].position.x, h, 3.0), Vector3(models[i].position.x, h - 0.02, 0), 9.0, "_3m_%s" % bodies[i])
	await _shot(Vector3(0, 1.3, 8.0), Vector3(0, 0.95, 0), 20.0, "_8m")
	# creator preview on the kit head (same renderer as the game)
	for m in models: m.visible = false
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("f3e6d2")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var ed := UiCharacterEditor.new("wardrobe")
	var ea := CharacterModel.default_appearance()
	ea.body = "slim"; ea.hair = "ca_hk_long_waves"; ea.hat = "none"; ea.eye_color = "#2e8049"
	ed.appearance = FaceStyle.with_preset(ea, "maple") if makeup else ea
	ed.set_anchors_preset(Control.PRESET_FULL_RECT)
	ed.offset_left = 40; ed.offset_top = 30; ed.offset_right = -40; ed.offset_bottom = -30
	layer.add_child(ed)
	await get_tree().create_timer(0.5).timeout
	ed._select_tab("face")
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "_creator.png")
	print("[facekit] saved ", out + "_creator.png")
	layer.queue_free()
	var bad := 0
	for m in models:
		for n in m.find_children("HeadKit", "MeshInstance3D", true, false): bad += 0 if (n as MeshInstance3D).mesh.get_surface_count() > 0 else 1
		if m.find_children("HeadKit", "MeshInstance3D", true, false).is_empty(): bad += 1
	print("[facekit] done, kit heads missing=%d" % bad)
	get_tree().quit(1 if bad > 0 else 0)

func _shot(pos: Vector3, look: Vector3, fov: float, tag: String) -> void:
	cam.fov = fov
	cam.position = pos
	cam.look_at(look)
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + tag + ".png")
	print("[facekit] saved ", out + tag + ".png")
