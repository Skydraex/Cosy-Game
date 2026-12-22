extends Node3D
## Hair kit sway check (hairkit): one character with a swaying style runs, turns, stops, jumps and swings a tool.
##   capture:  xvfb-run ... --fixed-fps 30 res://tests/hair_sway.tscn -- --out=/tmp/hair_sway [--hair=long_curls] [--body=slim]
##   headless: tools/godot.sh --headless --fixed-fps 30 res://tests/hair_sway.tscn -- --all
## Prints "HAIRSWAY ..." lines; ends with "HAIRSWAY ok" or "HAIRSWAY FAIL".
const SHOTS := [0.4, 0.9, 1.5, 1.86, 1.96, 2.1, 2.3, 2.8, 3.1, 3.3, 3.6, 3.85, 4.1, 4.5, 4.8, 5.6]

var m: CharacterModel
var cam: Camera3D
var t := 0.0
var args := {}
var shot_i := 0
var pos := Vector3.ZERO
var yaw := 0.0
var fails := 0
var max_dev := 0.0
var dev_rest := 0.0
var chopped := false
var busy := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if Engine.has_meta("hair_args"): args = Engine.get_meta("hair_args")      # tests/hair_all.gd runs several in one engine start
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.74, 0.85, 0.93)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 150, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.56, 0.72, 0.44)
	ground.material_override = gm
	add_child(ground)
	m = CharacterModel.new()
	add_child(m)
	var ap := CharacterModel.default_appearance()
	ap["hair"] = "ca_hk_" + String(args.get("hair", "long_curls"))
	ap["body"] = String(args.get("body", "slim"))
	ap["hair_color"] = "#8a4b2a"
	if ap.has("hat"): ap["hat"] = "none"
	m.set_appearance(ap)
	print("HAIRSWAY rig=", m.rig_kind, " hair=", m.get_appearance().get("hair"), " spring=", m.skeleton.get_node_or_null("HairSpring") != null,
		" hairbones=", _hair_bones().size())
	if m.skeleton.get_node_or_null("HairSpring") == null: fails += 1
	for n in m.skeleton.get_children():
		if n is MeshInstance3D and n.has_meta("hairkit") and String(n.name) == "Locks":      # (LocksTies uses a plain material)
			var sm = (n as MeshInstance3D).get_surface_override_material(0)
			print("HAIRSWAY mesh ", n.name, " shader=", sm.shader.resource_path if sm is ShaderMaterial else "none")
			if not (sm is ShaderMaterial): fails += 1
	cam = Camera3D.new()
	add_child(cam)
	cam.fov = 25
	cam.current = true
	m.play_locomotion()
	m.set_locomotion(0.0)

func _hair_bones() -> Array:
	var out: Array = []
	for i in m.skeleton.get_bone_count():
		if m.skeleton.get_bone_name(i).begins_with("Hair"): out.append(i)
	return out

## Largest swing of the hair away from its styled shape this frame, degrees (0 for rigid hair, INF if the sim broke).
func _deviation() -> float:
	var sp = m.skeleton.get_node_or_null("HairSpring")
	if sp == null: return 0.0
	return INF if is_nan(sp.swing_deg) else float(sp.swing_deg)

func _process(delta: float) -> void:
	if busy: return
	t += delta
	var speed := 0.0
	var y := 0.0
	if t > 0.6 and t < 3.0: speed = 4.2
	if t > 1.8 and t < 2.0: yaw += deg_to_rad(125.0) * delta / 0.2
	if t > 3.45 and t < 4.0:
		var u := (t - 3.45) / 0.55
		y = 4.0 * 0.55 * u * (1.0 - u)
	if t > 4.15 and not chopped:
		chopped = true
		for clip in ["chop", "hv/chop", "1H_Melee_Attack_Chop"]:
			if CharacterModel.has_animation(clip):
				m.play(clip, false)
				break
	if not chopped:
		m.set_locomotion(2.0 if speed > 0.0 else 0.0)
	pos += Vector3(sin(yaw), 0, cos(yaw)) * speed * delta
	m.position = pos + Vector3(0, y, 0)
	m.rotation.y = yaw
	var head := m.head_position()
	cam.global_position = Vector3(pos.x, 1.5, pos.z) + Vector3(1.9, 0.25, 2.3)
	cam.look_at(Vector3(pos.x, 1.42 + y * 0.6, pos.z))
	var d := _deviation()
	if is_inf(d) or is_nan(d):
		fails += 1
		print("HAIRSWAY non-finite bone at t=", t)
	else:
		max_dev = maxf(max_dev, d)
	if shot_i < SHOTS.size() and t >= SHOTS[shot_i]:
		print("HAIRSWAY t=%.2f dev=%.1f deg head=%s" % [t, d, head])
		if args.has("out"):
			busy = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/f_%02d.png" % [args.out, shot_i])
			busy = false
		shot_i += 1
	if t > 6.2:
		set_process(false)
		print("HAIRSWAY max deviation %.1f deg, at rest after settle %.1f deg" % [max_dev, d])
		if max_dev < 3.0 or d > 8.0:          # hair never moved, or did not settle back
			fails += 1
			print("HAIRSWAY FAIL sway range")
		if args.has("all"): await _all_styles()
		print("HAIRSWAY ok" if fails == 0 else "HAIRSWAY FAIL (%d)" % fails)
		_finish()

## Every kit style on every build, with and without a hat: loads, binds, sways or stays rigid as the index says.
func _all_styles() -> void:
	var o := CharacterModel.get_options()
	var hats: Array = []
	var bodies: Array = []
	var hairs: Array = []
	for c in o.categories:
		if c.id == "hat": hats = c.options.map(func(x): return x.id)
		if c.id == "body": bodies = c.options.map(func(x): return x.id)
		if c.id == "hair": hairs = c.options.map(func(x): return x.id).filter(func(x): return String(x).begins_with("ca_hk_"))
	print("HAIRSWAY kit styles in the creator: ", hairs)
	if hairs.size() < 8: fails += 1
	var kit := preload("res://assets/custom/characters/v2/kits/hair/hair_kit.gd")
	for b in bodies:
		for h in hairs:
			for hat in ["none", hats.back() if hats.size() > 1 else "none"]:
				var ap := m.get_appearance()
				ap["body"] = b
				ap["hair"] = h
				ap["hat"] = hat
				m.set_appearance(ap)
				await get_tree().process_frame
				await get_tree().process_frame
				var st: Dictionary = kit.style(String(h).trim_prefix("ca_hk_"))
				var want: bool = st.has("spring_file") and hat == "none"
				var has := m.skeleton.get_node_or_null("HairSpring") != null
				var meshes := m.skeleton.get_children().filter(func(n): return n is MeshInstance3D and n.has_meta("hairkit")).size()
				var d := _deviation()
				if want != has or meshes == 0 or is_inf(d) or d > 85.0:
					fails += 1
					print("HAIRSWAY FAIL ", b, " ", h, " hat=", hat, " sway=", has, " (want ", want, ") meshes=", meshes, " dev=", d)
	print("HAIRSWAY checked ", bodies.size(), " builds x ", hairs.size(), " styles x hat on/off")


func _finish() -> void:
	if Engine.has_meta("hair_args"): queue_free()
	else: get_tree().quit()
