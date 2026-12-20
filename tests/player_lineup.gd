extends Node3D
## Standalone CharacterModel showcase: 6 random outfits side by side, each in a different animation.
## Run:  godot res://tests/player_lineup.tscn  [-- --shot=/tmp/lineup.png --seed=3 --back]
const ANIMS := [["Idle", true], ["Walking_A", true], ["Cheer", true], ["1H_Melee_Attack_Chop", true],
	["Running_A", true], ["Sit_Floor_Idle", true]]

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	seed(int(args.get("seed", "7")))
	if args.has("humanoid"):
		# humanoid pipeline check on the retargeted-KayKit mock body (until Charart's new body lands)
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
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 20)
	ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.55, 0.72, 0.42)
	ground.material_override = gm
	add_child(ground)
	var held := ["", "", "", "res://assets/custom/tools/axe.glb", "", "res://assets/kaykit/restaurant/food_stew.gltf"]
	for i in 6:
		var m := CharacterModel.new()
		add_child(m)
		m.position = Vector3((i - 2.5) * 1.9, 0, 0)
		var ap := CharacterModel.random_appearance() if i > 0 else CharacterModel.default_appearance()
		if args.has("app"): ap = JSON.parse_string(args.app)
		if args.has("story"):
			var o := CharacterModel.get_options()
			for c in o.categories:
				if c.id in ["body", "face", "hair"]:
					var ca: Array = c.options.filter(func(x): return String(x.id).begins_with("ca_"))
					if not ca.is_empty(): ap[c.id] = ca[(i + (1 if c.id == "face" else 0)) % ca.size()].id
		m.set_appearance(ap)
		if args.has("loco"):
			m.play_locomotion()
			m.set_locomotion(i * 0.4)
		else:
			m.play(ANIMS[i][0], ANIMS[i][1])
		if held[i] != "": m.set_held(held[i])
		print("[lineup] ", i, " rig=", m.rig_kind, " ", ap)
	if args.has("raw"):
		var raw: Node3D = load("res://assets/kaykit/characters/Rogue.glb").instantiate()
		add_child(raw)
		raw.position = Vector3(-4.75, 0, 1.5)
		raw.get_node("AnimationPlayer").play("Idle")
	var cam := Camera3D.new()
	add_child(cam)
	var z := -7.0 if args.has("back") else 7.0
	cam.position = Vector3(0, 2.0, z)
	cam.look_at(Vector3(0, 1.1, 0))
	cam.fov = 55
	cam.current = true
	if args.has("shot"):
		await get_tree().create_timer(float(args.get("secs", "1.2"))).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		print("[lineup] saved ", args.shot)
		get_tree().quit()
