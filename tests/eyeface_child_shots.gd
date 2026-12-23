extends Node3D
## eyeface: Forward+ frames of the CHILD face variant (kits/face/face_child.glb) on Pip, the NPC child villager (children are
## NPC-only, never playable or romanceable): front / 3/4 portraits on a long lens, Pip idle and walking in a village-style frame
## next to an adult villager (Maple).
##   xvfb-run -a tools/godot.sh --rendering-driver vulkan --rendering-method forward_plus --resolution 1600x900 \
##     res://tests/eyeface_child_shots.tscn -- --out=/home/claude/eyefacework/child
## Asserts the child kit head is bound (one skinned HeadKit, every bind resolves). Exit code 1 on any failure.
const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")
var out := "/tmp/eyeface_child"
var pip := {}
var maple := {}
var fails := 0

func _check(ok: bool, what: String) -> void:
	if ok: print("[child] ok ", what)
	else:
		fails += 1
		push_error("[child] FAIL " + what)

func _look(build: String, preset: String) -> Dictionary:
	var a := CharacterModel.default_appearance()
	a.body = build
	a.hair = "ca_hk_long_waves"
	a.hat = "none"
	a.eye_color = "#2e8049"
	if preset != "": a = FaceStyle.with_preset(a, preset)
	a.body = build
	return a

func _bound(m: Node) -> bool:
	var heads := m.find_children("HeadKit", "MeshInstance3D", true, false)
	if heads.size() != 1: return false
	var mi := heads[0] as MeshInstance3D
	var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
	if sk == null or mi.skin == null: return false
	for i in mi.skin.get_bind_count():
		if sk.find_bone(String(mi.skin.get_bind_name(i))) < 0: return false
	return true

func _blink_w(m: Node) -> float:
	var w := 0.0
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var i := (mi as MeshInstance3D).find_blend_shape_by_name("blink")
		if i >= 0: w = maxf(w, (mi as MeshInstance3D).get_blend_shape_value(i))
	return w

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[child] saved ", path)

func _villager(id: String) -> Dictionary:
	for v in StoryDB.villagers():
		if String(v.get("id", "")) == id: return (v.get("appearance", {}) as Dictionary).duplicate(true)
	return {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	CharArtV2.use_face_kit = true
	print("[child] renderer ", RenderingServer.get_current_rendering_method(), " / ", RenderingServer.get_video_adapter_name())
	pip = _villager("pip")
	maple = _villager("maple")
	_check(String(pip.get("body", "")) == "child", "Pip's villager look is on the child body (%s)" % str(pip.get("body", "?")))
	await _walk()
	print("[child] done fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)

func _walk() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("b9d4e6")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9c0e6")
	env.environment.ambient_light_energy = 0.45
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe6c0")
	key.light_energy = 1.0
	key.rotation_degrees = Vector3(-35, 30, 0)
	key.shadow_enabled = true
	add_child(key)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.45, 0.6, 0.36)
	ground.material_override = gm
	add_child(ground)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	# a little village set: path, fence posts, a crate, a bench (primitive props, warm colours) so the frame reads as outdoors
	var path_m := MeshInstance3D.new()
	var pp := PlaneMesh.new(); pp.size = Vector2(2.2, 30)
	path_m.mesh = pp
	var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color("c9a97c")
	path_m.material_override = pmat
	path_m.position = Vector3(0, 0.005, -4)
	add_child(path_m)
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color("8a5a36"); wood.roughness = 0.9
	for i in 9:
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.09, 0.8, 0.09)
		post.mesh = bm; post.material_override = wood
		post.position = Vector3(-1.6, 0.4, -1.0 - i * 1.4)
		add_child(post)
	var rail := MeshInstance3D.new()
	var rm := BoxMesh.new(); rm.size = Vector3(0.05, 0.07, 12.0)
	rail.mesh = rm; rail.material_override = wood
	rail.position = Vector3(-1.6, 0.65, -6.6)
	add_child(rail)
	var crate := MeshInstance3D.new()
	var cm := BoxMesh.new(); cm.size = Vector3(0.55, 0.45, 0.55)
	crate.mesh = cm; crate.material_override = wood
	crate.position = Vector3(1.5, 0.225, -1.2)
	add_child(crate)
	var hedge := MeshInstance3D.new()
	var hm := SphereMesh.new(); hm.radius = 0.7; hm.height = 1.1
	hedge.mesh = hm
	var hmat := StandardMaterial3D.new(); hmat.albedo_color = Color("5f8a46")
	hedge.material_override = hmat
	hedge.position = Vector3(2.4, 0.45, -3.0)
	add_child(hedge)
	var kid := CharacterModel.new()
	kid.allow_child = true          # NPC path (SPEC v15): only villager models keep the child build
	add_child(kid)
	kid.set_appearance(pip)
	var adult := CharacterModel.new()
	add_child(adult)
	adult.set_appearance(maple if not maple.is_empty() else _look("slim", "maple"))
	adult.position = Vector3(0.75, 0, -0.2)
	await get_tree().create_timer(0.6).timeout
	_check(_bound(kid), "Pip has a bound kit head")
	_check(_bound(adult), "the adult villager has a bound kit head")
	var hb := kid.skeleton.find_bone("Head")
	var hy: float = (kid.skeleton.global_transform * kid.skeleton.get_bone_global_pose(hb)).origin.y
	print("[child] Pip head height %.2f m" % hy)
	_check(String(kid.get_appearance().get("body", "")) == "child" and hy < 1.3, "Pip renders on the child build (head at %.2f m)" % hy)
	# portraits: long lens, front and 3/4 (idle)
	adult.visible = false
	for v in [["front", 0.0], ["34", 32.0], ["34r", -32.0]]:
		var yaw := deg_to_rad(float(v[1]))
		var tgt := Vector3(0, hy + 0.04, 0)
		cam.fov = 8.0
		cam.position = tgt + Vector3(sin(yaw) * 2.4, 0.02, cos(yaw) * 2.4)
		cam.look_at(tgt)
		if kid.has_method("play"): kid.play("Idle")
		for i in 8: await get_tree().process_frame
		kid.set("_blink_t", 4.0)
		await _save(out + "_pip_%s.png" % v[0])
	# idle in the village frame with the adult. The adult's eyes: is a closed lid a blink caught mid-frame (CharacterModel's
	# random 0.14 s blink) or a stuck key? Record the blink weight at the shot, then hold both blink timers open and check
	# the lids sit at their rest weight (fc_blink_rest), never closed.
	adult.visible = true
	cam.fov = 30.0
	cam.position = Vector3(0.6, 1.25, 4.0)
	cam.look_at(Vector3(0.35, 0.95, 0))
	for i in 10: await get_tree().process_frame
	print("[child] adult blink weight before hold: %.2f (blink timer %.2f s)" % [_blink_w(adult), float(adult.get("_blink_t"))])
	for m in [kid, adult]: m.set("_blink_t", 4.0)
	for i in 4: await get_tree().process_frame
	var rest := float(adult.get_meta("fc_blink_rest", 0.0))
	_check(_blink_w(adult) <= rest + 0.05 and _blink_w(kid) <= float(kid.get_meta("fc_blink_rest", 0.0)) + 0.05,
		"lids open between blinks (adult blink %.2f, rest %.2f; Pip %.2f): no stuck blink key" % [_blink_w(adult), rest, _blink_w(kid)])
	await _save(out + "_village_idle.png")
	for m in [kid, adult]:
		m.play_locomotion()
		m.set_move_speed(1.4)
	var t := 0.0
	var shots := 0
	while t < 2.2:
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > 1.0 and shots == 0:
			adult.visible = false
			cam.fov = 14.0
			cam.position = Vector3(0.0, 1.0, 3.0)
			cam.look_at(Vector3(0.0, 0.85, 0))
			await get_tree().process_frame
			await _save(out + "_pip_walk_3m.png")
			shots = 1
		elif t > 1.6 and shots == 1:
			adult.visible = true
			for m in [kid, adult]: m.set("_blink_t", 4.0)
			cam.fov = 30.0
			cam.position = Vector3(0.6, 1.25, 4.0)
			cam.look_at(Vector3(0.35, 0.95, 0))
			await get_tree().process_frame
			await _save(out + "_village_walk.png")
			shots = 2
