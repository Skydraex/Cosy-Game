extends Node3D
## Animation team check: CharacterModels posed with clips from res://assets/custom/animations/hv_anims.res.
## Run: tools/godot.sh ... res://tests/anim_lineup.tscn -- --shot=/tmp/a.png --clips=axe_chop_2h@0.53,pickaxe_strike@0.5
##   each entry: clip@normalized_time ; --held=axe,pickaxe,... (tool basename per entry, "-" none) ; --back ; --side
##   other rigs: --rig=res://path/body.glb --lib=res://path/hv_anims.res  (plain GLB instance, no tools)
const LIB := "res://assets/custom/animations/hv_anims.res"
const GRIP_ROT := {"axe": 180.0, "pickaxe": 180.0, "hoe": 180.0, "hammer": 180.0, "watering_can": 180.0}

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.72, 0.84, 0.93)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(60, 20)
	ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.55, 0.72, 0.42)
	ground.material_override = gm
	add_child(ground)
	var lib: AnimationLibrary = load(String(args.get("lib", LIB)))
	var rig_path := String(args.get("rig", ""))
	var entries: PackedStringArray = String(args.get("clips", "axe_chop_2h@0.5")).split(",")
	var helds: PackedStringArray = String(args.get("held", "")).split(",")
	var spacing := 2.2
	for i in entries.size():
		var parts := entries[i].split("@")
		var clip := parts[0]
		var t := float(parts[1]) if parts.size() > 1 else 0.5
		var m: Node3D
		var ap := AnimationPlayer.new()
		if rig_path != "":
			m = (load(rig_path) as PackedScene).instantiate()
			add_child(m)
			for old in m.find_children("*", "AnimationPlayer", true, false): old.queue_free()
			# humanoid libs address "%GeneralSkeleton:<Bone>" like CharacterModel does
			var sks := m.find_children("*", "Skeleton3D", true, false)
			if not sks.is_empty() and m.get_node_or_null("%GeneralSkeleton") == null:
				var sk: Skeleton3D = sks[0]
				sk.name = "GeneralSkeleton"
				sk.owner = m
				sk.unique_name_in_owner = true
			m.add_child(ap)
		else:
			var cm := CharacterModel.new()
			add_child(cm)
			cm.anim_tree.active = false
			cm.get_node("Base").add_child(ap)
			m = cm
		m.position = Vector3((i - (entries.size() - 1) * 0.5) * spacing, 0, 0)
		if args.has("side"): m.rotation_degrees.y = -90
		ap.root_node = NodePath("..")
		ap.add_animation_library("hv", lib)
		if not lib.has_animation(clip):
			push_error("missing clip " + clip)
			continue
		var held := helds[i] if i < helds.size() else "-"
		if held != "-" and held != "" and m is CharacterModel:
			var path := "res://assets/custom/tools/%s.glb" % held
			if not ResourceLoader.exists(path): path = "res://assets/custom/farm/%s.glb" % held
			(m as CharacterModel).set_held(path)
			var hr: Node3D = m.get_node("Base/Rig/Skeleton3D/handslot_r/Held")
			for c in hr.get_children():
				(c as Node3D).rotation_degrees.y = GRIP_ROT.get(held.get_slice("_", 0) if not held.begins_with("watering") else "watering_can", 0.0)
		ap.play("hv/" + clip)
		ap.seek(t * lib.get_animation(clip).length, true)
		ap.pause()
		var lbl := Label3D.new()
		lbl.text = "%s @%.2f" % [clip, t]
		lbl.position = Vector3(0, 2.4, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.pixel_size = 0.004
		lbl.font_size = 48
		lbl.outline_size = 12
		m.add_child(lbl)
	var cam := Camera3D.new()
	add_child(cam)
	var w := maxf(entries.size() * spacing, 4.0)
	var z := -1.0 if args.has("back") else 1.0
	cam.position = Vector3(w * 0.25, 2.2, z * (w * 0.75 + 2.5))
	cam.look_at(Vector3(0, 1.0, 0))
	cam.fov = 45
	cam.current = true
	if args.has("shot"):
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		print("[anim_lineup] saved ", args.shot)
		get_tree().quit()
