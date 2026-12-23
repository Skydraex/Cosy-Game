extends Node3D
## Animation Polish review clips (P69 / v0.3), same format as the emote rounds r85 / r89: ONE character per clip, each frame
## a close-up panel (side-on, tracking) + a gameplay-camera panel (behind and above, ~6 m), 540 x 720 each, Forward+.
## The character really travels over a tiled floor, so foot skate is visible against the tiles.
##   xvfb-run -a tools/godot.sh --audio-driver Dummy --path <copy> --rendering-driver vulkan --rendering-method forward_plus \
##       --resolution 1280x720 --fixed-fps 30 res://tests/anim_review_shots.tscn -- --out=/tmp/animshots [--only=jog_start_stop,...]
## Writes <out>/<clip>/f###.jpg at 15 fps; tools/anim/review_webp.py turns them into animated WebP.
const STEP := 2                    # capture every 2nd 30 Hz frame = 15 fps
var out := "/tmp/animshots"
var only: Array = []
var cam: Camera3D
var model: CharacterModel
var speed := 0.0
var target := 0.0
var accel := 22.0
var decel := 26.0
var yaw_rate := 0.0
var y_vel := 0.0
var airborne := false
var _land_left := 0.0

## [id, body, script]; script = [[seconds, target speed, yaw deg/s, event], ...]  events: "jump", "" (accel/decel of the player)
const CLIPS := [
	["walk_start_stop", "slim", 6.0, 8.0, [[0.8, 0.0, 0.0, ""], [3.0, 1.85, 0.0, ""], [1.4, 0.0, 0.0, ""]]],
	["jog_start_stop", "slim", 22.0, 26.0, [[0.8, 0.0, 0.0, ""], [2.4, 4.8, 0.0, ""], [1.3, 0.0, 0.0, ""]]],
	["sprint_ease_jog", "slim", 22.0, 26.0, [[1.0, 4.8, 0.0, ""], [2.0, 6.5, 0.0, ""], [1.8, 4.8, 0.0, ""]]],
	["turn_on_the_spot", "slim", 22.0, 26.0, [[0.6, 0.0, 0.0, ""], [0.9, 0.0, 200.0, ""], [0.5, 0.0, 0.0, ""], [0.9, 0.0, -200.0, ""], [0.6, 0.0, 0.0, ""]]],
	["jump_land", "slim", 22.0, 26.0, [[0.8, 0.0, 0.0, ""], [1.3, 0.0, 0.0, "jump"], [0.6, 0.0, 0.0, ""], [1.6, 4.8, 0.0, ""], [1.2, 4.8, 0.0, "jump"], [0.8, 0.0, 0.0, ""]]],
	["villager_elder_walk", "elder", 6.0, 8.0, [[0.6, 0.0, 0.0, ""], [3.0, 1.25, 0.0, ""], [1.0, 0.0, 0.0, ""]]],
	["villager_child_walk", "child", 6.0, 8.0, [[0.6, 0.0, 0.0, ""], [3.0, 1.85, 0.0, ""], [1.0, 0.0, 0.0, ""]]],
	["villager_sturdy_m_hurry", "sturdy_m", 6.0, 8.0, [[0.6, 0.0, 0.0, ""], [3.0, 4.4, 0.0, ""], [1.2, 0.0, 0.0, ""]]],
]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(","))
	DirAccess.make_dir_recursive_absolute(out)
	GameState.profile = {"name": "", "appearance": CharacterModel.default_appearance()}
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("cfe3ef")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.86, 0.84, 0.8)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	# tiled floor (1 m tiles, alternating tones) so a skating foot reads against the ground
	for ix in range(-6, 40):
		for iz in range(-4, 4):
			var t := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.0, 0.05, 1.0)
			t.mesh = bm
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("a9c789") if (ix + iz) % 2 == 0 else Color("94b574")
			t.material_override = mat
			t.position = Vector3(ix + 0.5, -0.025, iz + 0.5)
			add_child(t)
	cam = Camera3D.new()
	cam.fov = 30
	add_child(cam)
	for c in CLIPS:
		if not only.is_empty() and not String(c[0]) in only: continue
		await _clip(c)
	print("[animshots] done -> ", out)
	get_tree().quit(0)

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func _clip(c: Array) -> void:
	var id: String = c[0]
	if model: model.queue_free()
	model = CharacterModel.new()
	model.allow_child = true
	add_child(model)
	var app := CharacterModel.default_appearance()
	app["body"] = c[1]
	if String(c[1]).ends_with("_m"):
		app["hair"] = "ca_hk_tousled_crop"
		var BT = load("res://assets/custom/characters/v2/body_types.gd")
		if BT: app = BT.with_face_preset(app, "m_cedar")
		app["body"] = c[1]
	model.set_appearance(app)
	model.anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL   # advanced by _sim only
	if model.get("_foot_lock") != null: model.get("_foot_lock").step_dt = 1.0 / 30.0
	model.position = Vector3(0, 0, 0)
	model.rotation.y = PI * 0.5          # faces +X: travels along the tiles
	accel = c[2]
	decel = c[3]
	speed = 0.0
	y_vel = 0.0
	airborne = false
	await _frames(12)
	DirAccess.make_dir_recursive_absolute("%s/%s" % [out, id])
	var k := 0
	var n := 0
	for seg in c[4]:
		target = seg[1]
		yaw_rate = seg[2]
		if seg[3] == "jump":
			y_vel = sqrt(2.0 * 21.0 * 0.85)
			airborne = true
			model.play_air()
		for f in int(round(float(seg[0]) * 30.0)):
			_sim(1.0 / 30.0)
			await _frames(1)
			n += 1
			if n % STEP == 0:
				await _shoot(id, k)
				k += 1
	print("[animshots] %s %d frames" % [id, k])

func _sim(dt: float) -> void:
	if _land_left > 0.0:
		_land_left -= dt
		if _land_left <= 0.0 and not airborne: model.play_locomotion()
	speed = move_toward(speed, target, (accel if target > speed else decel) * dt)
	model.rotation.y += deg_to_rad(yaw_rate) * dt
	var fwd := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	model.position += fwd * speed * dt
	if airborne:
		y_vel -= (21.0 if y_vel > 0.0 else 27.0) * dt
		model.position.y += y_vel * dt
		if model.position.y <= 0.0:
			model.position.y = 0.0
			airborne = false
			model.squash(0.035)
			if speed < 1.0: model.play("Jump_Land", false)
			else: model.play_locomotion()
			_land_left = 0.25
	model.drive_locomotion(speed, dt, "player")
	model.anim_tree.advance(dt)

func _shoot(id: String, k: int) -> void:
	var p := model.global_position
	var fwd := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var panels: Array = []
	for view in 2:
		if view == 0:
			cam.fov = 30
			cam.position = Vector3(p.x + 0.4, 1.05, 4.6)        # side-on, full body, tracking along the travel
			cam.look_at(Vector3(p.x, 0.85, 0))
		else:
			cam.fov = 50
			var back := Vector3(-1, 0, 0) if id.begins_with("turn") else -fwd
			cam.position = p + back * 5.2 + Vector3(1.2, 2.8, 1.6)
			cam.look_at(p + Vector3(0, 1.0, 0))
		await _frames(1)
		var img: Image = await _grab()
		panels.append(img.get_region(Rect2i(int((img.get_width() - 540) / 2), 0, 540, mini(720, img.get_height()))))
	var o := Image.create(1084, panels[0].get_height(), false, Image.FORMAT_RGB8)
	o.fill(Color("3f2d21"))
	o.blit_rect(panels[0], Rect2i(0, 0, 540, panels[0].get_height()), Vector2i(0, 0))
	o.blit_rect(panels[1], Rect2i(0, 0, 540, panels[1].get_height()), Vector2i(544, 0))
	o.save_jpg("%s/%s/f%03d.jpg" % [out, id, k], 0.9)
