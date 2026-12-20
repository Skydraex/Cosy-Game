extends Node3D
## Standalone Player sandbox (no world/HUD needed): flat ground + a step + a ramp, one local Player.
## Run:  godot res://tests/player_sandbox.tscn -- --shot=/tmp/sb.png [--steps=res://tests/player_sb_steps.gd]
var player: Player

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("humanoid"):
		CharacterModel.humanoid_body_override = CharacterModel.RETARGET_GLB
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.72, 0.84, 0.93)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60), Color(0.55, 0.72, 0.42))
	_box(Vector3(0, 0.15, -6), Vector3(4, 0.3, 2), Color(0.7, 0.6, 0.5))    # small step
	_box(Vector3(5, 0.5, -3), Vector3(1, 1, 1), Color(0.6, 0.5, 0.4))       # crate
	player = Player.new()
	player.setup({"peer_id": 1, "name": "Sandbox", "appearance": CharacterModel.default_appearance(), "position": Vector3(0, 0.05, 0)})
	add_child(player)
	if args.has("shot"):
		await get_tree().create_timer(1.0).timeout
		if args.has("steps"):
			var s = load(args.steps)
			await s.run(self)
		await snap(args.shot)
		get_tree().quit()

func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[sandbox] saved ", path)

func _box(pos: Vector3, size: Vector3, col: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new(); m.albedo_color = col
	mi.material_override = m
	body.add_child(mi)
	add_child(body)
