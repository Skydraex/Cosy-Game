extends Node3D
## Animation Polish review clips (P69 / v0.3), same format as the emote rounds r85 / r89: ONE character per clip, each frame
## a close-up panel (side-on, tracking) + a gameplay-camera panel (behind and above, ~6 m), 540 x 720 each, Forward+.
## The character really travels over a tiled floor, so foot skate is visible against the tiles.
##   xvfb-run -a tools/godot.sh --audio-driver Dummy --path <copy> --rendering-driver vulkan --rendering-method forward_plus \
##       --resolution 1280x720 --fixed-fps 30 res://tests/anim_review_shots.tscn -- --out=/tmp/animshots [--only=jog_start_stop,...]
## Writes <out>/<clip>/f###.jpg at 15 fps; tools/anim/review_webp.py turns them into animated WebP.
var args_drape_log := false      # --drape_log: print the skirt drape blend weights (wardrobe, AD r98 diagnosis)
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
	["slope_and_stairs", "slim", 6.0, 8.0, [[0.8, 0.0, 0.0, ""], [5.5, 1.85, 0.0, ""], [1.2, 0.0, 0.0, ""]]],
]
## Phase 2 (r2): actions from and back to the idle (entry/exit crossfades), reaction faces, villager loops.
## [id, body, held model, [[clip | "loco" | "face:<kind>", seconds], ...]]
const ACTIONS := [
	["axe_chop_entry_exit", "slim", "res://assets/custom/tools/axe.glb", [["loco", 0.6], ["hv/axe_chop_2h", 1.05], ["hv/axe_chop_2h", 1.05], ["loco", 1.0]]],
	["net_swoop_entry_exit", "slim", "res://assets/custom/tools/bug_net.glb", [["loco", 0.6], ["hv/net_swoop", 1.25], ["loco", 1.0]]],
	["fish_catch_face", "slim", "res://assets/custom/tools/fishing_rod.glb", [["hv/fish_wait", 0.8], ["hv/fish_catch", 1.1], ["hv/fish_lift", 0.55], ["hv/fish_present", 0.65], ["hv/fish_present_hold", 1.2], ["loco", 0.8]]],
	["bench_sit_stand", "slim", "", [["loco", 0.6], ["hv/sit_bench_down", 1.0], ["hv/sit_bench_idle", 1.6], ["hv/sit_bench_up", 0.8], ["loco", 0.8]], {"bench": true}],
	["side_sit_skirt", "slim", "", [["loco", 0.6], ["hv/sit_side_down", 1.5], ["hv/sit_side_idle", 3.0], ["hv/sit_side_up", 1.2], ["loco", 0.6]], {"app": {"legs": "ca_long_skirt"}}],
	["side_sit_twirl_skirt", "slim", "", [["loco", 0.6], ["hv/sit_side_down", 1.5], ["hv/sit_side_idle", 3.0], ["hv/sit_side_up", 1.2], ["loco", 0.6]], {"app": {"legs": "ca_skirt"}}],
	["side_sit_apron_dress", "sturdy", "", [["loco", 0.4], ["hv/sit_side_down", 1.5], ["hv/sit_side_idle", 2.0], ["hv/sit_side_up", 1.2]], {"app": {"top": "ca_apron_dress"}}],
	["hammer_loop", "sturdy", "res://assets/custom/tools/hammer.glb", [["loco", 0.6], ["hv/hammer_tap", 2.5], ["loco", 0.8]]],
	["villager_talk_3", "elder", "", [["loco", 0.5], ["hv/talk_3", 3.0], ["loco", 0.6]]],
	["villager_craft_bench", "sturdy_m", "", [["hv/craft_bench", 3.2], ["loco", 0.6]]],
	["level_up_face", "slim", "", [["loco", 0.4], ["face:level_up", 2.0]]],
]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(","))
		if a == "--drape_log": args_drape_log = true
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
	_terrain()
	for c in CLIPS:
		if not only.is_empty() and not String(c[0]) in only: continue
		await _clip(c)
	for c in ACTIONS:
		if not only.is_empty() and not String(c[0]) in only: continue
		await _action(c)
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
	model.position = Vector3(0, 0, TERRAIN_Z if id == "slope_and_stairs" else 0.0)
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
	if absf(model.position.z - TERRAIN_Z) < 1.0 and not airborne: model.position.y = _ground(model.position.x)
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
			var up := 0.35 if id.begins_with("jump") else 0.0   # r1 AD: the hop left the close-up; pulled back + up for jumps
			var back := 1.25 if id.begins_with("jump") else 1.0
			cam.position = Vector3(p.x + 0.4, 1.05 + up + maxf(0.0, p.y), p.z + 4.6 * back)
			cam.look_at(Vector3(p.x, 0.85 + up * 0.8 + maxf(0.0, p.y), p.z))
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

# ------------------------------------------------------------------ r2: slope + stairs lane (z = TERRAIN_Z)
const TERRAIN_Z := 20.0
var _bench: Node3D = null
## Where the sitter must stand: 0.42 m in front of the bench origin. sit_bench_down moves the hips 0.40 m back (the KayKit
## Sit_Chair convention), so they land on the seat centre. The village's markers are 0.05 m in front, which starts the sit
## standing INSIDE the seat (r3 note to Village / Systems).
const BENCH_STAND_OFF := 0.42
## Ramp up 12 degrees (x 2..6), flat top (6..7.5), five 0.17 m steps down (0.35 m deep), flat.
func _ground(x: float) -> float:
	var top := tan(deg_to_rad(12.0)) * 4.0
	if x < 2.0: return 0.0
	if x < 6.0: return tan(deg_to_rad(12.0)) * (x - 2.0)
	if x < 7.5: return top
	var k := int(floor((x - 7.5) / 0.35)) + 1
	return maxf(top - 0.17 * minf(k, 5.0), top - 0.85)

func _terrain() -> void:
	var top := tan(deg_to_rad(12.0)) * 4.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("c9b48f")
	var mat2 := StandardMaterial3D.new()
	mat2.albedo_color = Color("b39d78")
	var add_box := func(pos: Vector3, size: Vector3, rot_z: float, m: Material) -> void:
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = m
		b.add_child(mi)
		b.position = pos
		b.rotation.z = rot_z
		add_child(b)
	# lane floor
	add_box.call(Vector3(5.0, -0.5, TERRAIN_Z), Vector3(30.0, 1.0, 3.0), 0.0, mat2)
	# ramp: a slab whose top surface runs from (2, 0) to (6, top)
	var a := deg_to_rad(12.0)
	var L := 4.0 / cos(a)
	add_box.call(Vector3(4.0, top * 0.5, TERRAIN_Z) + Basis(Vector3(0, 0, 1), a) * Vector3(0, -0.25, 0), Vector3(L, 0.5, 2.0), a, mat)
	# fill under the ramp top and the landing
	add_box.call(Vector3(6.75, top * 0.5, TERRAIN_Z), Vector3(1.5, top, 2.0), 0.0, mat)
	for k in 5:
		var h := top - 0.17 * float(k + 1)
		if h <= 0.001: continue
		add_box.call(Vector3(7.5 + 0.35 * k + 0.175, h * 0.5, TERRAIN_Z), Vector3(0.35, h, 2.0), 0.0, mat)

func _action(c: Array) -> void:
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
	var opts: Dictionary = c[4] if c.size() > 4 else {}
	for k in opts.get("app", {}): app[k] = opts.app[k]
	model.set_appearance(app)
	model.anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if model.get("_foot_lock") != null: model.get("_foot_lock").step_dt = 1.0 / 30.0
	model.position = Vector3(0, 0, 0)
	model.rotation.y = PI * 0.35
	if _bench: _bench.queue_free()
	_bench = null
	if opts.get("bench", false):
		# the village's own bench, placed the way world_village._bench_at places it: the seat marker (where the sitter
		# stands, facing f) is 5 cm in front of the bench origin, bench yaw = face_yaw(bench, bench + f)
		var f := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
		var bp := "res://assets/custom/environment/decor/bench.glb"
		if ResourceLoader.exists(bp):
			_bench = (load(bp) as PackedScene).instantiate()
			add_child(_bench)
			_bench.position = model.position - f * BENCH_STAND_OFF
			_bench.rotation.y = atan2(-f.x, -f.z)
	if String(c[2]) != "": model.set_held(String(c[2]))
	await _frames(12)
	DirAccess.make_dir_recursive_absolute("%s/%s" % [out, id])
	var k := 0
	var n := 0
	for step in c[3]:
		var what: String = step[0]
		if what == "loco": model.play_locomotion()
		elif what.begins_with("face:"): model.react_face(what.substr(5))
		else: model.play(what, what.ends_with("_idle") or what.ends_with("_hold") or what.ends_with("_wait") or what.begins_with("hv/talk") or what == "hv/hammer_tap" or what == "hv/craft_bench")
		for f in int(round(float(step[1]) * 30.0)):
			model.drive_locomotion(0.0, 1.0 / 30.0, "player")
			model.anim_tree.advance(1.0 / 30.0)
			await _frames(1)
			n += 1
			if args_drape_log and n % 6 == 0: _log_drape(id, n, what)
			if n % STEP == 0:
				await _shoot_action(id, k)
				k += 1
	print("[animshots] %s %d frames" % [id, k])

func _log_drape(id: String, n: int, what: String) -> void:
	var line := ""
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.visible: continue
		for key in ["sit_side", "sit_cross"]:
			var i := m.find_blend_shape_by_name(key)
			if i >= 0: line += " %s.%s=%.2f" % [m.name, key, m.get_blend_shape_value(i)]
	var sp = model.find_children("ClothSpring", "", true, false)
	print("[drape] %s f%d %s spring=%s act=%s%s" % [id, n, what, str(not sp.is_empty()), model.current_action(), line])

## Close-up (face + hands, 3/4 front) + gameplay camera for a standing action.
func _shoot_action(id: String, k: int) -> void:
	var p := model.global_position
	var f := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var r := f.cross(Vector3.UP)
	var panels: Array = []
	for view in 2:
		if view == 0:
			cam.fov = 30
			var full := id.begins_with("bench") or id.begins_with("villager") or id.begins_with("side_sit")
			cam.position = p + f * (3.6 if full else 2.6) - r * 1.2 + Vector3(0, 1.2 if full else 1.45, 0)
			cam.look_at(p + Vector3(0, 0.85 if full else 1.2, 0))
		else:
			cam.fov = 50
			cam.position = p - f * 4.6 + r * 1.8 + Vector3(0, 2.9, 0)
			cam.look_at(p + Vector3(0, 1.0, 0))
		await _frames(1)
		var img: Image = await _grab()
		panels.append(img.get_region(Rect2i(int((img.get_width() - 540) / 2), 0, 540, mini(720, img.get_height()))))
	var o := Image.create(1084, panels[0].get_height(), false, Image.FORMAT_RGB8)
	o.fill(Color("3f2d21"))
	o.blit_rect(panels[0], Rect2i(0, 0, 540, panels[0].get_height()), Vector2i(0, 0))
	o.blit_rect(panels[1], Rect2i(0, 0, 540, panels[1].get_height()), Vector2i(544, 0))
	o.save_jpg("%s/%s/f%03d.jpg" % [out, id, k], 0.9)
