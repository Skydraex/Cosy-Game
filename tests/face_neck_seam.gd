extends Node3D
## facecustom: kit-head neck seam check (HeadKit meets Body_Torso). Forward+, eye level, long lens.
##   xvfb-run -a tools/godot.sh --rendering-driver vulkan --rendering-method forward_plus --resolution 1600x900 \
##     res://tests/face_neck_seam.tscn -- --out=/tmp/fcn/after
## Writes <out>_still.png: rows slim / sturdy / elder / child; columns cardigan front, cardigan 3/4, apron dress front, apron dress 3/4.
##        <out>_motion.png: same four builds in the apron dress, neck crops at walk / run / turn / run-turn.
const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")
const BUILDS := ["slim", "sturdy", "elder", "child"]
const TOPS := ["ca_cardigan", "ca_apron_dress"]   # creator top ids (wardrobe.json "creator")
const TILE := Vector2i(400, 225)
var out := "/tmp/fcn/neck"
var cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	load("res://assets/custom/characters/v2/charart_v2.gd").use_face_kit = true
	_stage()
	await _stills()
	await _motion()
	print("[neck] done")
	get_tree().quit(0)

func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9a94b0")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9c0e6")
	env.environment.ambient_light_energy = 0.4
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe6c0")
	key.light_energy = 1.05
	key.rotation_degrees = Vector3(-30, 28, 0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("9a94d0")
	fill.light_energy = 0.35
	fill.rotation_degrees = Vector3(-8, -55, 0)
	add_child(fill)
	cam = Camera3D.new()
	cam.fov = 9.0
	add_child(cam)
	cam.current = true

func _make(build: String, top: String) -> CharacterModel:
	var a := CharacterModel.default_appearance()
	a.body = build
	a.top = top
	a.hair = "ca_hk_bob_fringe"        # short hair: the neck must be visible
	a.hat = "none"
	a.eye_color = "#2e8049"
	var m := CharacterModel.new()
	m.secondary_motion = false
	add_child(m)
	m.set_appearance(a)
	if String(m.get_appearance().get("top", "")) != top: push_error("[neck] top %s not applied (got %s)" % [top, m.get_appearance().get("top", "")])
	return m

## Neck height (between chin and collar) for framing.
func _neck_y(m: CharacterModel) -> float:
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var nb := sk.find_bone("Neck")
	if nb < 0: return m.head_position().y - 0.08
	return (sk.global_transform * sk.get_bone_global_pose(nb).origin).y + 0.02

func _grab(m: CharacterModel, yaw_deg: float) -> Image:
	var y := _neck_y(m)
	var a := deg_to_rad(yaw_deg)
	var dir := Vector3(sin(a), 0, cos(a))
	cam.position = m.global_position + Vector3(0, y - m.global_position.y + 0.02, 0) + dir * 3.0
	cam.look_at(m.global_position + Vector3(0, y - m.global_position.y, 0))
	await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var w := img.get_width()
	var h := img.get_height()
	var cw := int(h * 16.0 / 9.0 * 0.5)
	var crop := img.get_region(Rect2i(w / 2 - cw / 2, h / 4, cw, h / 2))   # centre, half height
	crop.resize(TILE.x, TILE.y)
	return crop

func _sheet(tiles: Array, cols: int, path: String) -> void:
	var rows := int(ceil(tiles.size() / float(cols)))
	var sheet := Image.create(TILE.x * cols, TILE.y * rows, false, (tiles[0] as Image).get_format())
	for i in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, TILE), Vector2i((i % cols) * TILE.x, (i / cols) * TILE.y))
	sheet.save_png(path)
	print("[neck] saved ", path)

func _stills() -> void:
	var tiles := []
	for b in BUILDS:
		for t in TOPS:
			var m := _make(b, t)
			await get_tree().create_timer(0.4).timeout
			if m.has_method("set") : m.set("_blink_t", 9.0)
			for yaw in [0.0, 35.0]:
				tiles.append(await _grab(m, yaw))
			m.queue_free()
			await get_tree().process_frame
	await _sheet(tiles, 4, out + "_still.png")

func _motion() -> void:
	var tiles := []
	for b in BUILDS:
		var m := _make(b, "ca_apron_dress")
		await get_tree().create_timer(0.4).timeout
		for ph in [[1.6, 0.0], [4.5, 0.0], [1.6, 2.2], [4.5, -3.0]]:
			m.play_locomotion()
			m.set_move_speed(ph[0])
			var t := 0.0
			while t < 0.9:
				await get_tree().process_frame
				var dt := get_process_delta_time()
				t += dt
				m.rotation.y += float(ph[1]) * dt
			tiles.append(await _grab(m, rad_to_deg(m.rotation.y)))
		m.queue_free()
		await get_tree().process_frame
	await _sheet(tiles, 4, out + "_motion.png")
